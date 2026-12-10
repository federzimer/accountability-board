-- Run with psql in an empty disposable PostgreSQL database.
\set ON_ERROR_STOP on
begin;
do $$ begin
  if not exists(select from pg_roles where rolname = 'authenticated') then
    create role authenticated;
  end if;
end $$;
create schema auth;
create table auth.users (id uuid primary key, email text not null);
create function auth.uid() returns uuid language sql stable as
$$ select nullif(current_setting('request.jwt.claim.sub', true),'')::uuid $$;
grant usage on schema auth to authenticated;
create table public.cards(id uuid primary key, user_id uuid, status text);
\ir ../supabase/migrations/20260602_mentorship_portal.sql
\ir ../supabase/migrations/20261210_protect_member_role.sql
grant select, insert, update on public.members to authenticated;
insert into auth.users values
('00000000-0000-4000-8000-000000000001','member@example.invalid'),
('00000000-0000-4000-8000-000000000002','admin@example.invalid');
update public.members set role='admin' where email='admin@example.invalid';

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000001';
update public.members set name='Updated name' where user_id=auth.uid();
do $$ begin
  if not exists(select from public.members where user_id=auth.uid() and name='Updated name' and role='member') then
    raise exception 'Ordinary profile update did not persist';
  end if;
  begin
    update public.members set role='admin' where user_id=auth.uid();
    raise exception 'Expected a restricted member-role update';
  exception when insufficient_privilege then null;
  end;
end $$;

set local request.jwt.claim.sub = '00000000-0000-4000-8000-000000000002';
update public.members set role='admin' where email='member@example.invalid';
do $$ begin
  if not exists(select from public.members where email='member@example.invalid' and role='admin') then
    raise exception 'Existing administrator could not assign a role';
  end if;
end $$;
rollback;
