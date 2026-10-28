-- Let waiters bootstrap floor organization when the restaurant has no sections.
-- Owners and managers retain their existing full management policy.
create policy sections_waiter_create
  on public.sections
  for insert to authenticated
  with check (
    public.has_role(array['owner','manager','waiter']::public.app_role[])
    and (created_by is null or created_by = (select auth.uid()))
  );

create trigger section_audit
  after insert or update or delete on public.sections
  for each row execute function public.log_row_change();
