-- Only the edge function's service role can look up email-based status.
create or replace function public.lookup_premium_status(lookup_email text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from auth.users u
    join public.user_profiles p on p.user_id = u.id
    where lower(u.email) = lower(trim(lookup_email))
      and p.is_premium = true
      and p.is_deleted = false
      and u.deleted_at is null
  );
$$;

revoke all on function public.lookup_premium_status(text) from public, anon, authenticated;
grant execute on function public.lookup_premium_status(text) to service_role;
