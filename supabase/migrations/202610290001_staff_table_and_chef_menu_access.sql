-- Allow waiters to add dining tables and chefs to add menu dishes in the app.
-- Existing owner/manager management policies remain unchanged.

create policy dining_tables_staff_create on public.dining_tables
  for insert to authenticated
  with check (
    public.has_role(array['owner','manager','waiter']::public.app_role[])
    and (created_by is null or created_by = (select auth.uid()))
  );

create policy menu_items_chef_create on public.menu_items
  for insert to authenticated
  with check (
    public.has_role(array['owner','manager','chef']::public.app_role[])
    and (created_by is null or created_by = (select auth.uid()))
  );

create trigger dining_table_audit
  after insert or update or delete on public.dining_tables
  for each row execute function public.log_row_change();
