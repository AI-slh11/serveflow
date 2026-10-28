-- Keep table ordering atomic while making the RPC independent of incidental
-- table grants/RLS policies. Authorization and all user input checks remain
-- explicit here; the public and anonymous roles cannot call this function.
create or replace function public.create_staff_order(
  p_table_id uuid,
  p_items jsonb,
  p_notes text default null
)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $$
declare
  result uuid;
  line jsonb;
  item public.menu_items;
  qty integer;
begin
  if auth.uid() is null
     or not public.has_role(array['owner','manager','waiter']::public.app_role[]) then
    raise exception 'Only an active owner, manager, or waiter can create table orders';
  end if;

  if p_table_id is null then
    raise exception 'Choose a table';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) = 0 then
    raise exception 'Add at least one menu item';
  end if;

  if not exists (
    select 1
    from public.dining_tables dt
    join public.sections s on s.id = dt.section_id
    where dt.id = p_table_id
      and s.is_active
      and dt.status not in ('reserved','needs_cleaning','cleaning_in_progress')
  ) then
    raise exception 'The selected table is unavailable. Refresh the floor and choose another table.';
  end if;

  insert into public.orders(table_id, order_type, status, notes, created_by)
  values (p_table_id, 'dine_in', 'open', nullif(trim(p_notes), ''), auth.uid())
  returning id into result;

  for line in select value from jsonb_array_elements(p_items) loop
    if jsonb_typeof(line) <> 'object'
       or coalesce(line->>'menu_item_id', '') = ''
       or coalesce(line->>'quantity', '') !~ '^[0-9]+$' then
      raise exception 'Each order line must include a valid dish and quantity';
    end if;

    qty := (line->>'quantity')::integer;
    if qty < 1 or qty > 50 then
      raise exception 'Quantity must be between 1 and 50';
    end if;

    select mi.* into item
    from public.menu_items mi
    where mi.id = (line->>'menu_item_id')::uuid
      and mi.is_available
      and not mi.inventory_blocked;
    if not found then
      raise exception 'A selected menu item is unavailable';
    end if;

    insert into public.order_items(
      order_id, menu_item_id, quantity, unit_price, gst_rate,
      status, notes, created_by
    ) values (
      result, item.id, qty, item.price, item.gst_rate,
      'sent', nullif(trim(line->>'notes'), ''), auth.uid()
    );
  end loop;

  update public.dining_tables
  set status = 'order_pending'
  where id = p_table_id;

  return result;
end;
$$;

revoke all on function public.create_staff_order(uuid, jsonb, text) from public, anon;
grant execute on function public.create_staff_order(uuid, jsonb, text) to authenticated;
