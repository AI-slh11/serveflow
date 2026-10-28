-- Prevent inventory/billing RPCs from reporting success after a partial operation.

-- Public feedback must be submitted through the one-time token RPC. A permissive
-- INSERT policy would let an anonymous caller bypass token validation entirely.
drop policy if exists feedback_insert on public.guest_feedback;

-- This helper is only intended to run from the inventory synchronization trigger.
revoke all on function public.recompute_menu_inventory(uuid) from public, anon, authenticated;

create or replace function public.log_wastage(
  p_ingredient_id uuid,
  p_quantity numeric,
  p_notes text default null
) returns void
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $$
declare
  batch record;
  left_qty numeric := p_quantity;
  take_qty numeric;
begin
  if not public.has_role(array['owner','manager','accountant','chef']::public.app_role[]) then
    raise exception 'Not authorized';
  end if;
  if p_quantity is null or p_quantity <= 0 then
    raise exception 'Quantity must be positive';
  end if;

  perform 1 from public.ingredients where id = p_ingredient_id for update;
  if not found then
    raise exception 'Ingredient not found';
  end if;

  for batch in
    select id, quantity_remaining, unit_cost
    from public.inventory_batches
    where ingredient_id = p_ingredient_id and quantity_remaining > 0
    order by expiry_date nulls last, purchase_date, created_at
    for update
  loop
    exit when left_qty <= 0;
    take_qty := least(left_qty, batch.quantity_remaining);
    update public.inventory_batches
      set quantity_remaining = quantity_remaining - take_qty
      where id = batch.id;
    insert into public.stock_transactions(
      ingredient_id, batch_id, transaction_type, quantity, unit_cost,
      notes, actor_id, created_by
    ) values (
      p_ingredient_id, batch.id, 'wastage', -take_qty, batch.unit_cost,
      p_notes, auth.uid(), auth.uid()
    );
    left_qty := left_qty - take_qty;
  end loop;

  if left_qty > 0 then
    raise exception 'Wastage quantity exceeds available batch stock';
  end if;

  update public.ingredients
    set stock_on_hand = stock_on_hand - p_quantity
    where id = p_ingredient_id;
  insert into public.inventory_alerts(ingredient_id, alert_type, message, severity)
    values (p_ingredient_id, 'wastage', 'Wastage recorded: ' || p_quantity, 'info');
end;
$$;

create or replace function public.receive_purchase_order(p_po_id uuid, p_lines jsonb)
returns void
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $$
declare
  line jsonb;
  item public.purchase_order_items;
  po public.purchase_orders;
  qty numeric;
  cost numeric;
  purchased_on date;
  expires_on date;
begin
  if not public.has_role(array['owner','manager','accountant']::public.app_role[]) then
    raise exception 'Not authorized';
  end if;
  if p_lines is null then raise exception 'Add at least one received purchase order line'; end if;
  if jsonb_typeof(p_lines) <> 'array' then raise exception 'Received purchase order lines must be an array'; end if;
  if jsonb_array_length(p_lines) = 0 then raise exception 'Add at least one received purchase order line'; end if;

  select * into po from public.purchase_orders where id = p_po_id for update;
  if not found then raise exception 'Purchase order not found'; end if;
  if po.status in ('cancelled', 'received') then
    raise exception 'This purchase order cannot receive more goods';
  end if;

  for line in select value from jsonb_array_elements(p_lines)
  loop
    select * into item
      from public.purchase_order_items
      where id = (line->>'item_id')::uuid and purchase_order_id = p_po_id
      for update;
    if not found then raise exception 'Purchase order line not found'; end if;

    qty := (line->>'quantity')::numeric;
    cost := coalesce((line->>'unit_cost')::numeric, item.unit_cost);
    purchased_on := coalesce((line->>'purchase_date')::date, current_date);
    expires_on := (line->>'expiry_date')::date;
    if qty is null or qty <= 0 or qty > item.quantity_ordered - item.quantity_received then
      raise exception 'Received quantity must be positive and cannot exceed the outstanding quantity';
    end if;
    if cost is null or cost < 0 then raise exception 'Unit cost cannot be negative'; end if;
    if expires_on is not null and expires_on < purchased_on then
      raise exception 'Expiry date cannot be before the purchase date';
    end if;

    insert into public.inventory_batches(
      ingredient_id, purchase_order_item_id, supplier_id, batch_code,
      purchase_date, expiry_date, quantity_received, quantity_remaining,
      unit_cost, created_by
    ) values (
      item.ingredient_id, item.id, po.supplier_id, line->>'batch_code',
      purchased_on, expires_on, qty, qty, cost, auth.uid()
    );
    update public.purchase_order_items
      set quantity_received = quantity_received + qty, unit_cost = cost
      where id = item.id;
  end loop;

  update public.purchase_orders
    set status = case
      when not exists (
        select 1 from public.purchase_order_items
        where purchase_order_id = p_po_id and quantity_received < quantity_ordered
      ) then 'received'
      else 'partially_received'
    end
    where id = p_po_id;
end;
$$;

create or replace function public.apply_coupon(p_bill_id uuid, p_code text)
returns numeric
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $$
declare
  c public.coupons;
  b public.bills;
  discount_amt numeric;
begin
  if not public.has_role(array['owner','manager','waiter','accountant']::public.app_role[]) then
    raise exception 'Not authorized';
  end if;
  if p_code is null or btrim(p_code) = '' then raise exception 'Enter a coupon code'; end if;

  select * into b from public.bills where id = p_bill_id for update;
  if not found then raise exception 'Bill not found'; end if;
  if b.status not in ('draft', 'pending_approval') then
    raise exception 'Coupon can only be applied to an unpaid bill';
  end if;

  select * into c
    from public.coupons
    where upper(code) = upper(btrim(p_code))
      and is_active
      and (starts_at is null or starts_at <= now())
      and (ends_at is null or ends_at >= now())
      and (usage_limit is null or usage_count < usage_limit)
    for update;
  if not found then raise exception 'Coupon is invalid or expired'; end if;
  if b.subtotal < c.minimum_spend then raise exception 'Minimum spend not reached'; end if;

  discount_amt := case c.discount_type
    when 'percent' then b.subtotal * c.discount_value / 100
    else c.discount_value
  end;
  if c.max_discount is not null then discount_amt := least(discount_amt, c.max_discount); end if;
  discount_amt := least(greatest(discount_amt, 0), b.subtotal);

  update public.bills
    set discount = discount_amt,
        coupon_id = c.id,
        status = case when discount_amt > b.subtotal * 0.1 then 'pending_approval' else status end
    where id = b.id;
  update public.coupons set usage_count = usage_count + 1 where id = c.id;
  return discount_amt;
end;
$$;

create or replace function public.distribute_tip_pool(p_pool_id uuid)
returns void
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $$
declare
  total_hours numeric;
  pool public.tip_pools;
begin
  if not public.has_role(array['owner','manager','accountant']::public.app_role[]) then
    raise exception 'Not authorized';
  end if;
  select * into pool from public.tip_pools where id = p_pool_id for update;
  if not found then raise exception 'Tip pool not found'; end if;

  select sum(extract(epoch from (coalesce(check_out, now()) - check_in)) / 3600)
    into total_hours
    from public.staff_attendance
    where check_in::date = pool.business_date
      and coalesce(check_out, now())::date <= pool.business_date + 1;
  if coalesce(total_hours, 0) <= 0 then
    raise exception 'No shift hours recorded for this date';
  end if;

  insert into public.tip_distributions(tip_pool_id, staff_id, amount, created_by)
    select pool.id, staff_id, pool.tips_collected * hours / total_hours, auth.uid()
    from (
      select staff_id, sum(extract(epoch from (coalesce(check_out, now()) - check_in)) / 3600) hours
      from public.staff_attendance
      where check_in::date = pool.business_date
        and coalesce(check_out, now())::date <= pool.business_date + 1
      group by staff_id
    ) s
    on conflict(tip_pool_id, staff_id) do update set amount = excluded.amount;
end;
$$;

create or replace function public.create_purchase_order(
  p_supplier_id uuid,
  p_expected_at date,
  p_notes text,
  p_items jsonb
) returns uuid
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $$
declare
  po_id uuid;
  line jsonb;
  ingredient_id uuid;
  qty numeric;
  unit_cost numeric;
begin
  if not public.has_role(array['owner','manager','accountant']::public.app_role[]) then
    raise exception 'Not authorized';
  end if;
  if p_supplier_id is null or not exists(select 1 from public.suppliers where id = p_supplier_id and is_active) then
    raise exception 'Active supplier not found';
  end if;
  if p_items is null then raise exception 'Add at least one purchase order item'; end if;
  if jsonb_typeof(p_items) <> 'array' then raise exception 'Purchase order items must be an array'; end if;
  if jsonb_array_length(p_items) = 0 then raise exception 'Add at least one purchase order item'; end if;

  insert into public.purchase_orders(supplier_id, expected_at, notes, status, ordered_at, created_by)
    values(p_supplier_id, p_expected_at, p_notes, 'submitted', now(), auth.uid())
    returning id into po_id;

  for line in select value from jsonb_array_elements(p_items)
  loop
    ingredient_id := (line->>'ingredient_id')::uuid;
    qty := (line->>'quantity_ordered')::numeric;
    unit_cost := (line->>'unit_cost')::numeric;
    if qty is null or qty <= 0 or unit_cost is null or unit_cost < 0 then
      raise exception 'Purchase quantity must be positive and unit cost cannot be negative';
    end if;
    if not exists(select 1 from public.ingredients where id = ingredient_id and is_active) then
      raise exception 'Active ingredient not found';
    end if;
    insert into public.purchase_order_items(
      purchase_order_id, ingredient_id, quantity_ordered, unit_cost, created_by
    ) values (po_id, ingredient_id, qty, unit_cost, auth.uid());
  end loop;

  return po_id;
end;
$$;

create or replace function public.create_and_calculate_payroll(
  p_starts_on date,
  p_ends_on date,
  p_hourly_rates jsonb,
  p_tip_pool_rate numeric default 0
) returns uuid
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $$
declare
  v_period_id uuid;
begin
  if not public.has_role(array['owner','manager','accountant']::public.app_role[]) then
    raise exception 'Not authorized';
  end if;
  if p_starts_on is null or p_ends_on is null or p_ends_on < p_starts_on then
    raise exception 'Choose a valid payroll date range';
  end if;
  if p_hourly_rates is null or jsonb_typeof(p_hourly_rates) <> 'object' then
    raise exception 'Set hourly rates for the payroll roles';
  end if;
  if p_tip_pool_rate is null or p_tip_pool_rate < 0 or p_tip_pool_rate > 100 then
    raise exception 'Tip pool rate must be between 0 and 100';
  end if;

  insert into public.payroll_periods(starts_on, ends_on, hourly_rates, tip_pool_rate, created_by)
    values(p_starts_on, p_ends_on, p_hourly_rates, p_tip_pool_rate, auth.uid())
    returning id into v_period_id;
  perform public.calculate_payroll(v_period_id);
  if not exists(select 1 from public.payroll_entries pe where pe.period_id = v_period_id) then
    raise exception 'No attendance hours were recorded in this payroll period';
  end if;
  return v_period_id;
end;
$$;

create or replace function public.create_and_distribute_tip_pool(
  p_business_date date,
  p_tips_collected numeric
) returns uuid
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $$
declare
  pool_id uuid;
begin
  if not public.has_role(array['owner','manager','accountant']::public.app_role[]) then
    raise exception 'Not authorized';
  end if;
  if p_business_date is null or p_tips_collected is null or p_tips_collected < 0 then
    raise exception 'Enter a business date and a non-negative tip amount';
  end if;
  insert into public.tip_pools(business_date, tips_collected, created_by)
    values(p_business_date, p_tips_collected, auth.uid())
    returning id into pool_id;
  perform public.distribute_tip_pool(pool_id);
  return pool_id;
end;
$$;

grant execute on function public.log_wastage(uuid,numeric,text) to authenticated;
grant execute on function public.receive_purchase_order(uuid,jsonb) to authenticated;
grant execute on function public.apply_coupon(uuid,text) to authenticated;
grant execute on function public.distribute_tip_pool(uuid) to authenticated;
grant execute on function public.create_purchase_order(uuid,date,text,jsonb) to authenticated;
grant execute on function public.create_and_calculate_payroll(date,date,jsonb,numeric) to authenticated;
grant execute on function public.create_and_distribute_tip_pool(date,numeric) to authenticated;
