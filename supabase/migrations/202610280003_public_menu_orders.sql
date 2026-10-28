-- Public customer menu and takeaway ordering. The RPCs expose only published
-- menu fields and validate every order before writing it to the kitchen queue.
create or replace function public.public_menu(p_locale text default 'en')
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'name', case p_locale
          when 'ml' then coalesce(nullif(c.name_ml, ''), c.name_en)
          when 'ta' then coalesce(nullif(c.name_ta, ''), c.name_en)
          else c.name_en
        end,
        'items', coalesce((
          select jsonb_agg(jsonb_build_object(
            'id', m.id,
            'name', case p_locale
              when 'ml' then coalesce(nullif(m.name_ml, ''), m.name_en)
              when 'ta' then coalesce(nullif(m.name_ta, ''), m.name_en)
              else m.name_en
            end,
            'description', m.description,
            'price', m.price,
            'vegetarian', m.is_vegetarian
          ) order by m.name_en)
          from public.menu_items m
          where m.category_id = c.id
            and m.is_available
            and not m.inventory_blocked
        ), '[]'::jsonb)
      ) order by c.sort_order, c.name_en
    ), '[]'::jsonb
  )
  from public.menu_categories c
  where c.is_active
    and exists (
      select 1 from public.menu_items m
      where m.category_id = c.id
        and m.is_available
        and not m.inventory_blocked
    );
$$;

create or replace function public.create_public_order(
  p_guest_name text,
  p_phone text,
  p_items jsonb,
  p_notes text default null
)
returns bigint
language plpgsql
security definer
set search_path = public
as $$
declare
  order_id uuid;
  order_no bigint;
  line jsonb;
  item public.menu_items;
  quantity integer;
  order_notes text;
begin
  if length(trim(coalesce(p_guest_name, ''))) not between 1 and 120 then
    raise exception 'Enter a name of 1 to 120 characters';
  end if;
  if length(trim(coalesce(p_phone, ''))) not between 5 and 30 then
    raise exception 'Enter a valid phone number';
  end if;
  if p_items is null or jsonb_typeof(p_items) is distinct from 'array' then
    raise exception 'Choose between 1 and 30 menu items';
  end if;
  if jsonb_array_length(p_items) < 1 or jsonb_array_length(p_items) > 30 then
    raise exception 'Choose between 1 and 30 menu items';
  end if;

  order_notes := left('Online order for ' || trim(p_guest_name)
    || ' · ' || trim(p_phone)
    || case when nullif(trim(coalesce(p_notes, '')), '') is null then ''
       else ' · ' || trim(p_notes) end, 500);

  insert into public.orders(order_type, status, notes, created_by)
    values ('takeaway', 'open', order_notes, null)
    returning id, order_number into order_id, order_no;

  for line in select value from jsonb_array_elements(p_items)
  loop
    quantity := (line->>'quantity')::integer;
    if quantity is null or quantity < 1 or quantity > 20 then
      raise exception 'Each item quantity must be between 1 and 20';
    end if;
    select * into item from public.menu_items
      where id = (line->>'menu_item_id')::uuid
        and is_available
        and not inventory_blocked;
    if not found then
      raise exception 'A selected menu item is no longer available';
    end if;
    insert into public.order_items(
      order_id, menu_item_id, quantity, unit_price, gst_rate, status, created_by
    ) values (
      order_id, item.id, quantity, item.price, item.gst_rate, 'taken', null
    );
  end loop;

  return order_no;
end;
$$;

revoke all on function public.public_menu(text) from public;
revoke all on function public.create_public_order(text, text, jsonb, text) from public;
grant execute on function public.public_menu(text) to anon, authenticated;
grant execute on function public.create_public_order(text, text, jsonb, text) to anon, authenticated;
