-- Let every active staff role raise and handle shared tasks from their portal.
-- The existing task_owner_guard trigger still requires staff to accept tasks
-- themselves and limits completion to the assigned staff member or managers.
drop policy if exists tasks_create on public.tasks;
create policy tasks_create on public.tasks
for insert
with check (
  public.has_role(array[
    'owner','manager','waiter','chef','housekeeping','front_desk','accountant'
  ]::public.app_role[])
  and (assignee_id is null or assignee_id = auth.uid() or public.has_role(array['owner','manager']::public.app_role[]))
  and status = 'raised'
);

drop policy if exists tasks_update on public.tasks;
create policy tasks_update on public.tasks
for update
using (
  public.has_role(array[
    'owner','manager','waiter','chef','housekeeping','front_desk','accountant'
  ]::public.app_role[])
)
with check (
  public.has_role(array[
    'owner','manager','waiter','chef','housekeeping','front_desk','accountant'
  ]::public.app_role[])
);
