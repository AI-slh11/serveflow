-- Give signed-in staff a narrowly-scoped profile read path and build one
-- bill automatically for every order, including waiter, room-service, and
-- public online orders.

grant usage on schema public to authenticated;
grant select on public.profiles to authenticated;
drop policy if exists profiles_read on public.profiles;
create policy profiles_read on public.profiles for select to authenticated
  using (id = (select auth.uid()) or public.has_role(array['owner','manager']::public.app_role[]));

create or replace function public.my_staff_profile()
returns table(id uuid, full_name text, role public.app_role, is_active boolean)
language sql
stable
security definer
set search_path = pg_catalog, public, auth
as $$
  select p.id, p.full_name, p.role, p.is_active
  from public.profiles p
  where auth.uid() is not null
    and p.id = (select auth.uid())
  limit 1;
$$;
revoke all on function public.my_staff_profile() from public, anon;
grant execute on function public.my_staff_profile() to authenticated;

-- One bill per order, and at most one bill line per order item.
create unique index if not exists bills_order_id_unique_idx
  on public.bills(order_id);
create unique index if not exists bill_items_order_item_unique_idx
  on public.bill_items(order_item_id)
  where order_item_id is not null;

-- Internal marker lets the trigger refresh totals without weakening the
-- normal manager approval guard on direct bill edits.
create or replace function public.guard_sensitive_changes()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  r public.app_role;
  limit_percent numeric;
  limit_amount numeric;
begin
  r := public.current_role();
  if tg_table_name = 'menu_items'
     and (old.price is distinct from new.price or old.gst_rate is distinct from new.gst_rate)
     and r not in ('owner','manager') then
    raise exception 'Only a manager can change menu prices or tax';
  end if;
  if tg_table_name = 'order_items' then
    if (old.unit_price is distinct from new.unit_price or old.quantity is distinct from new.quantity
        or old.menu_item_id is distinct from new.menu_item_id or old.notes is distinct from new.notes)
       and r not in ('owner','manager','waiter') then
      raise exception 'Role cannot edit order items';
    end if;
    if old.status is distinct from new.status and new.status = 'voided'
       and r not in ('owner','manager') then
      raise exception 'Only a manager can void an item';
    end if;
  end if;
  if tg_table_name = 'bills' then
    if current_setting('app.serveflow_rebuild_bill', true) = old.id::text then
      return new;
    end if;
    if (old.discount is distinct from new.discount or old.total is distinct from new.total
        or old.subtotal is distinct from new.subtotal or old.cgst is distinct from new.cgst
        or old.sgst is distinct from new.sgst)
       and r not in ('owner','manager','accountant') then
      raise exception 'Bill edits require manager approval';
    end if;
    if old.discount is distinct from new.discount then
      select coalesce((value->>'percent')::numeric,10), coalesce((value->>'amount')::numeric,500)
        into limit_percent, limit_amount
        from public.settings where key = 'discount_approval_limit';
      if coalesce(new.discount,0) > limit_amount
         or (coalesce(new.subtotal,0) > 0 and new.discount / new.subtotal * 100 > limit_percent) then
        if r not in ('owner','manager') or new.approved_by is null then
          raise exception 'Discount requires manager approval';
        end if;
      end if;
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.refresh_order_bill_from_items()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  target_order_id uuid;
  target_order_number bigint;
  target_booking_id uuid;
  target_bill_id uuid;
  current_bill_status text;
  subtotal_amount numeric(10,2);
  tax_amount numeric(10,2);
begin
  target_order_id := case when tg_op = 'DELETE' then old.order_id else new.order_id end;

  select o.order_number, o.booking_id into target_order_number, target_booking_id
  from public.orders o where o.id = target_order_id;
  if not found then
    if tg_op = 'DELETE' then return old; else return new; end if;
  end if;
  -- Room-service orders attached to a stay are charged to the guest folio at
  -- checkout, so do not also create a separate restaurant bill for them.
  if target_booking_id is not null then
    if tg_op = 'DELETE' then return old; else return new; end if;
  end if;

  if exists (select 1 from public.bills b where b.order_id = target_order_id and b.status = 'paid') then
    raise exception 'A paid order cannot be changed; create a new order instead';
  end if;

  insert into public.bills(order_id, invoice_number, status, created_by)
  values (target_order_id, 'SF-ORD-' || target_order_number::text, 'draft',
          (select o.created_by from public.orders o where o.id = target_order_id))
  on conflict (order_id) do nothing;

  select b.id, b.status into target_bill_id, current_bill_status
  from public.bills b where b.order_id = target_order_id for update;

  insert into public.bill_items(bill_id, order_item_id, description, quantity, unit_price, gst_rate, tax_amount, created_by)
  select target_bill_id, oi.id, coalesce(mi.name_en, 'Menu item'), oi.quantity, oi.unit_price,
         oi.gst_rate, round(oi.quantity * oi.unit_price * oi.gst_rate / 100, 2), oi.created_by
  from public.order_items oi
  left join public.menu_items mi on mi.id = oi.menu_item_id
  where oi.order_id = target_order_id and oi.status <> 'voided'
  on conflict (order_item_id) where order_item_id is not null
  do update set description = excluded.description,
                quantity = excluded.quantity,
                unit_price = excluded.unit_price,
                gst_rate = excluded.gst_rate,
                tax_amount = excluded.tax_amount;

  delete from public.bill_items bi
  where bi.bill_id = target_bill_id
    and bi.order_item_id is not null
    and not exists (
      select 1 from public.order_items oi
      where oi.id = bi.order_item_id and oi.order_id = target_order_id and oi.status <> 'voided'
    );

  select coalesce(round(sum(bi.quantity * bi.unit_price), 2), 0),
         coalesce(round(sum(bi.tax_amount), 2), 0)
    into subtotal_amount, tax_amount
  from public.bill_items bi where bi.bill_id = target_bill_id;

  perform set_config('app.serveflow_rebuild_bill', target_bill_id::text, true);
  update public.bills
     set subtotal = subtotal_amount,
         cgst = round(tax_amount / 2, 2),
         sgst = tax_amount - round(tax_amount / 2, 2),
         total = subtotal_amount + tax_amount,
         status = case when current_bill_status = 'draft' then 'draft' else current_bill_status end
   where id = target_bill_id;
  perform set_config('app.serveflow_rebuild_bill', '', true);

  if tg_op = 'DELETE' then return old; else return new; end if;
end;
$$;
revoke all on function public.refresh_order_bill_from_items() from public, anon, authenticated;
drop trigger if exists order_item_bill_refresh on public.order_items;
create trigger order_item_bill_refresh
after insert or update of status, quantity, unit_price, gst_rate, menu_item_id or delete
on public.order_items for each row execute function public.refresh_order_bill_from_items();

-- Payment posting is serialized against the bill row and cannot overcharge.
create or replace function public.record_bill_payment(
  p_bill_id uuid,
  p_amount numeric,
  p_method text,
  p_reference text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  target_bill public.bills;
  already_paid numeric(10,2);
  payment_id uuid;
begin
  if auth.uid() is null or not public.has_role(array['owner','manager','waiter','accountant']::public.app_role[]) then
    raise exception 'Not authorized to take payment';
  end if;
  if p_amount is null or p_amount <= 0 or p_method is null or p_method not in ('cash','upi','card') then
    raise exception 'Enter a positive amount and a valid payment method';
  end if;
  select * into target_bill from public.bills where id = p_bill_id for update;
  if not found or target_bill.status = 'void' then
    raise exception 'Bill not found or has been voided';
  end if;
  select coalesce(sum(amount),0) into already_paid from public.payments where bill_id = p_bill_id;
  if round(p_amount,2) > greatest(0, target_bill.total - already_paid) then
    raise exception 'Payment exceeds the remaining bill balance';
  end if;
  insert into public.payments(bill_id,amount,method,reference,received_by,created_by)
    values(p_bill_id,round(p_amount,2),p_method,nullif(trim(p_reference),''),auth.uid(),auth.uid())
    returning id into payment_id;
  update public.bills set status = case
    when already_paid + round(p_amount,2) >= target_bill.total then 'paid'
    else 'issued'
  end where id = p_bill_id;
  if already_paid + round(p_amount,2) >= target_bill.total then
    update public.orders set status = 'paid' where id = target_bill.order_id;
  end if;
  return payment_id;
end;
$$;
revoke all on function public.record_bill_payment(uuid,numeric,text,text) from public, anon;
grant execute on function public.record_bill_payment(uuid,numeric,text,text) to authenticated;

-- Backfill active historic orders. Inserting existing order lines into a bill
-- runs the same trigger and produces the same GST snapshot as future orders.
do $$
declare
begin
  insert into public.bills(order_id,invoice_number,status,subtotal,cgst,sgst,total,created_by)
  select o.id, 'SF-ORD-' || o.order_number::text, 'draft', totals.subtotal,
         round(totals.tax / 2, 2), totals.tax - round(totals.tax / 2, 2),
         totals.subtotal + totals.tax, o.created_by
  from public.orders o
  cross join lateral (
    select coalesce(round(sum(oi.quantity * oi.unit_price),2),0)::numeric(10,2) as subtotal,
           coalesce(round(sum(round(oi.quantity * oi.unit_price * oi.gst_rate / 100,2)),2),0)::numeric(10,2) as tax
    from public.order_items oi where oi.order_id = o.id and oi.status <> 'voided'
  ) totals
  where exists (select 1 from public.order_items oi where oi.order_id = o.id and oi.status <> 'voided')
    and o.booking_id is null
    and not exists (select 1 from public.bills existing where existing.order_id = o.id)
  on conflict (order_id) do nothing;

  insert into public.bill_items(bill_id,order_item_id,description,quantity,unit_price,gst_rate,tax_amount,created_by)
  select b.id, oi.id, coalesce(mi.name_en,'Menu item'), oi.quantity, oi.unit_price, oi.gst_rate,
         round(oi.quantity * oi.unit_price * oi.gst_rate / 100,2), oi.created_by
  from public.bills b
  join public.order_items oi on oi.order_id = b.order_id and oi.status <> 'voided'
  left join public.menu_items mi on mi.id = oi.menu_item_id
  where b.status <> 'paid'
    and not exists (select 1 from public.orders o where o.id = b.order_id and o.booking_id is not null)
  on conflict (order_item_id) where order_item_id is not null do nothing;
end;
$$;
