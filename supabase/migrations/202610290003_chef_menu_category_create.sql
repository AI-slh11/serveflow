-- Allow chefs to create menu categories without granting update or delete access.
create policy menu_categories_chef_create
  on public.menu_categories
  for insert to authenticated
  with check (
    public.has_role(array['owner','manager','chef']::public.app_role[])
    and (created_by is null or created_by = (select auth.uid()))
  );

create trigger menu_category_audit
  after insert or update or delete on public.menu_categories
  for each row execute function public.log_row_change();
