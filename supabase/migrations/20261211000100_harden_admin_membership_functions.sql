-- KINI007: narrowly harden the three callable admin/membership functions.
-- REVIEWED AGAINST LIVE STAGING S5 CSV ON 2026-12-10.
-- Apply to Staging only after owner approval and a verified backup.
-- This migration does not change membership plans, prices, durations, or tables.

begin;

-- 1) Existing admin helper already uses an empty search_path.
--    Keep its body unchanged; remove inherited PUBLIC/anon execution while
--    retaining authenticated execution required by existing RLS policies.
revoke all on function public.is_active_admin() from public;
revoke all on function public.is_active_admin() from anon;
grant execute on function public.is_active_admin() to authenticated;

-- 2) Make the second admin helper independent of caller-controlled search_path.
--    IMPORTANT: anon EXECUTE is intentionally retained because the public
--    stores SELECT policy evaluates is_kini007_admin() for {anon,authenticated}.
create or replace function public.is_kini007_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select exists (
    select 1
    from public.admin_users
    where user_id = (select auth.uid())
      and is_active = true
  );
$function$;

revoke all on function public.is_kini007_admin() from public;
revoke all on function public.is_kini007_admin() from anon;
grant execute on function public.is_kini007_admin() to authenticated;
grant execute on function public.is_kini007_admin() to anon;

-- 3) Preserve the existing membership approval/rejection behavior, while
--    fixing search_path and schema-qualifying all non-local objects.
create or replace function public.kini007_review_membership_payment(
  p_payment_id uuid,
  p_approve boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_payment public.kini007_membership_payments%rowtype;
  v_membership public.kini007_memberships%rowtype;
  v_months integer;
begin
  if not public.is_kini007_admin() then
    raise exception 'Admin access required';
  end if;

  select *
    into v_payment
    from public.kini007_membership_payments
   where id = p_payment_id
   for update;

  if not found or v_payment.status <> 'pending' then
    raise exception 'Pending payment not found';
  end if;

  select *
    into v_membership
    from public.kini007_memberships
   where id = v_payment.membership_id
   for update;

  if not found
     or v_membership.status <> 'pending'
     or v_membership.seller_id <> v_payment.seller_id then
    raise exception 'Pending membership not found';
  end if;

  if not p_approve then
    update public.kini007_membership_payments
       set status = 'rejected',
           reviewed_at = pg_catalog.now(),
           reviewed_by = (select auth.uid())
     where id = p_payment_id;

    update public.kini007_memberships
       set status = 'rejected'
     where id = v_membership.id;
    return;
  end if;

  v_months := case v_membership.duration_code
    when 'monthly' then 1
    when 'quarterly' then 3
    when 'half_yearly' then 6
    when 'yearly' then 12
    else 0
  end;

  if v_months = 0 then
    raise exception 'Invalid membership duration';
  end if;

  update public.kini007_membership_payments
     set status = 'verified',
         reviewed_at = pg_catalog.now(),
         reviewed_by = (select auth.uid())
   where id = p_payment_id;

  update public.kini007_memberships
     set status = 'active',
         starts_at = pg_catalog.now(),
         expires_at = pg_catalog.now()
           + pg_catalog.make_interval(months => v_months),
         approved_at = pg_catalog.now(),
         approved_by = (select auth.uid())
   where id = v_membership.id;
end;
$function$;

revoke all on function public.kini007_review_membership_payment(uuid, boolean) from public;
revoke all on function public.kini007_review_membership_payment(uuid, boolean) from anon;
grant execute on function public.kini007_review_membership_payment(uuid, boolean) to authenticated;

commit;

-- Post-apply verification (run separately as read-only SELECT):
-- SELECT p.proname, p.prosecdef, p.proconfig,
--        has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_exec,
--        has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_exec
-- FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
-- WHERE n.nspname = 'public'
--   AND p.proname IN ('is_active_admin','is_kini007_admin','kini007_review_membership_payment')
-- ORDER BY p.proname;
