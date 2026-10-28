alter table public.profiles add column if not exists email text;
create unique index if not exists profiles_email_lower_idx on public.profiles(lower(email)) where email is not null;

create or replace function public.create_staff_order(p_table_id uuid,p_items jsonb,p_notes text default null)
returns uuid
language plpgsql
set search_path=public
as $$
declare
  result uuid;
  line jsonb;
  item public.menu_items;
  qty int;
begin
  if not public.has_role(array['owner','manager','waiter']::public.app_role[]) then
    raise exception 'Only an owner, manager, or waiter can create table orders';
  end if;
  if p_items is null or jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then
    raise exception 'Add at least one menu item';
  end if;
  if not exists(select 1 from public.dining_tables where id=p_table_id and status not in ('reserved','needs_cleaning','cleaning_in_progress')) then
    raise exception 'Choose an available table';
  end if;
  insert into public.orders(table_id,order_type,status,notes,created_by)
  values(p_table_id,'dine_in','open',nullif(trim(p_notes),''),auth.uid()) returning id into result;
  for line in select value from jsonb_array_elements(p_items) loop
    qty:=(line->>'quantity')::int;
    if qty<1 or qty>50 then raise exception 'Quantity must be between 1 and 50'; end if;
    select * into item from public.menu_items where id=(line->>'menu_item_id')::uuid and is_available;
    if not found then raise exception 'A selected menu item is unavailable'; end if;
    insert into public.order_items(order_id,menu_item_id,quantity,unit_price,gst_rate,status,notes,created_by)
    values(result,item.id,qty,item.price,item.gst_rate,'sent',nullif(trim(line->>'notes'),''),auth.uid());
  end loop;
  update public.dining_tables set status='order_pending' where id=p_table_id;
  return result;
end;
$$;
revoke all on function public.create_staff_order(uuid,jsonb,text) from public,anon;
grant execute on function public.create_staff_order(uuid,jsonb,text) to authenticated;
