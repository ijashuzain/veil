-- Lets an existing premium member grant premium to another registered user.
-- Returns: 'granted', 'already_premium', 'not_found', 'self', or raises.
create or replace function public.grant_premium_by_email(target_email text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid := auth.uid();
  target_id uuid;
  target_premium boolean;
begin
  if caller_id is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  if not exists (
    select 1 from public.user_profiles p
    where p.user_id = caller_id and p.is_premium = true and p.is_deleted = false
  ) then
    raise exception 'not_premium' using errcode = '42501';
  end if;

  select u.id into target_id
  from auth.users u
  join public.user_profiles p on p.user_id = u.id
  where lower(u.email) = lower(trim(target_email))
    and u.deleted_at is null
    and p.is_deleted = false
  limit 1;

  if target_id is null then
    return 'not_found';
  end if;

  if target_id = caller_id then
    return 'self';
  end if;

  select p.is_premium into target_premium
  from public.user_profiles p where p.user_id = target_id;

  if target_premium then
    return 'already_premium';
  end if;

  update public.user_profiles
  set is_premium = true, updated_at = now()
  where user_id = target_id;

  return 'granted';
end;
$$;

revoke all on function public.grant_premium_by_email(text) from public, anon;
grant execute on function public.grant_premium_by_email(text) to authenticated;
