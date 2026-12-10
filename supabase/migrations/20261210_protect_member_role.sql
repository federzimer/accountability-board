-- Members may create and edit their own profiles. Privileged role assignment
-- remains available to the database owner, the service role and existing admins.
create or replace function public.guard_member_privileges()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if current_user in ('authenticated', 'anon') and not public.is_admin() then
    if tg_op = 'INSERT' then
      if new.role is distinct from 'member' then
        raise exception 'Member profiles must start with the member role' using errcode='42501';
      end if;
    elsif new.role is distinct from old.role or new.user_id is distinct from old.user_id then
      raise exception 'Only administrators can reassign a member or change their role' using errcode='42501';
    end if;
  end if;
  return new;
end;
$$;

create trigger members_guard_privileges before insert or update on public.members
for each row execute function public.guard_member_privileges();
