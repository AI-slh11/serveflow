create table if not exists public.staff_invites(
  token_hash text primary key check(length(token_hash)=64),
  email text not null,
  role public.app_role not null check(role<>'owner'),
  language text not null default 'en' check(language in ('en','ml','ta')),
  invited_by uuid not null references public.profiles(id),
  expires_at timestamptz not null,
  used_at timestamptz,
  created_at timestamptz not null default now()
);
alter table public.staff_invites enable row level security;
revoke all on public.staff_invites from public,anon,authenticated;

create or replace function public.consume_staff_invite(p_token_hash text,p_email text)
returns table(invited_role public.app_role,invited_by uuid,invited_language text)
language sql
security definer
set search_path=public
as $$
  update public.staff_invites i
    set used_at=now()
    where i.token_hash=p_token_hash
      and lower(i.email)=lower(trim(p_email))
      and i.used_at is null
      and i.expires_at>now()
    returning i.role,i.invited_by,i.language;
$$;
revoke all on function public.consume_staff_invite(text,text) from public,anon,authenticated;
grant execute on function public.consume_staff_invite(text,text) to service_role;
