-- Seed useful owner-editable rules and ensure settings edits are protected
-- and visible in the append-only audit log.
insert into public.settings(key,value,description) values
  ('cancellation_rules','{"full_refund_days":7,"partial_refund_days":2,"partial_refund_percent":50,"late_refund_percent":0}'::jsonb,'Booking cancellation refund rules'),
  ('gstin','{"value":""}'::jsonb,'GST registration number for invoices')
on conflict(key) do nothing;

drop policy if exists settings_read on public.settings;
create policy settings_read on public.settings
for select using(public.has_role(array['owner','manager']::public.app_role[]));

drop policy if exists settings_manage on public.settings;
create policy settings_manage on public.settings
for all using(public.has_role(array['owner','manager']::public.app_role[]))
with check(public.has_role(array['owner','manager']::public.app_role[]));

drop trigger if exists settings_audit on public.settings;
create trigger settings_audit after insert or update or delete on public.settings
for each row execute function public.log_row_change();
