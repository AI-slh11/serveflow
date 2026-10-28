-- A shared trigger function cannot safely reference NEW/OLD fields for other
-- tables in a compound boolean expression: PostgreSQL may evaluate the field
-- access before the table-name condition. Keep each row shape in its own
-- branch so bill rebuilds and order edits do not read menu_items fields.
create or replace function public.guard_sensitive_changes()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $$
declare
  r public.app_role;
  limit_percent numeric;
  limit_amount numeric;
begin
  r := public.current_role();

  if tg_table_name = 'menu_items' then
    if (old.price is distinct from new.price or old.gst_rate is distinct from new.gst_rate)
       and coalesce(r not in ('owner','manager'), true) then
      raise exception 'Only a manager can change menu prices or tax';
    end if;
  elsif tg_table_name = 'order_items' then
    if (old.unit_price is distinct from new.unit_price
        or old.quantity is distinct from new.quantity
        or old.menu_item_id is distinct from new.menu_item_id
        or old.notes is distinct from new.notes)
       and coalesce(r not in ('owner','manager','waiter'), true) then
      raise exception 'Role cannot edit order items';
    end if;
    if old.status is distinct from new.status and new.status = 'voided'
       and coalesce(r not in ('owner','manager'), true) then
      raise exception 'Only a manager can void an item';
    end if;
  elsif tg_table_name = 'bills' then
    if current_setting('app.serveflow_rebuild_bill', true) = old.id::text then
      return new;
    end if;
    if (old.discount is distinct from new.discount
        or old.total is distinct from new.total
        or old.subtotal is distinct from new.subtotal
        or old.cgst is distinct from new.cgst
        or old.sgst is distinct from new.sgst)
       and coalesce(r not in ('owner','manager','accountant'), true) then
      raise exception 'Bill edits require manager approval';
    end if;
    if old.discount is distinct from new.discount then
      select coalesce((value->>'percent')::numeric,10),
             coalesce((value->>'amount')::numeric,500)
        into limit_percent, limit_amount
        from public.settings where key = 'discount_approval_limit';
      if coalesce(new.discount,0) > coalesce(limit_amount,500)
         or (coalesce(new.subtotal,0) > 0
             and new.discount / new.subtotal * 100 > coalesce(limit_percent,10)) then
        if coalesce(r not in ('owner','manager'), true) or new.approved_by is null then
          raise exception 'Discount requires manager approval';
        end if;
      end if;
    end if;
  end if;

  return new;
end;
$$;
