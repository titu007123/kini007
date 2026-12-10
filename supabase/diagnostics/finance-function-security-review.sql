-- KINI007 Q11 — Function ownership, ACL and policy dependency review
-- READ ONLY. Run each SELECT separately in Supabase Staging.
-- Do not run any GRANT/REVOKE or DDL from this file.

-- Q11-A. Function owner, ACL, security mode and fixed settings.
select
  n.nspname as schema_name,
  p.proname as function_name,
  pg_get_function_identity_arguments(p.oid) as arguments,
  r.rolname as function_owner,
  p.prosecdef as security_definer,
  coalesce(array_to_string(p.proconfig, ', '), '') as function_settings,
  coalesce(p.proacl::text, '(default ACL; inspect effective privileges below)') as stored_acl,
  has_function_privilege('public', p.oid, 'EXECUTE') as public_can_execute,
  has_function_privilege('anon', p.oid, 'EXECUTE') as anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_can_execute,
  has_function_privilege('service_role', p.oid, 'EXECUTE') as service_role_can_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
join pg_roles r on r.oid = p.proowner
where n.nspname = 'public'
  and p.prokind = 'f'
order by p.proname, pg_get_function_identity_arguments(p.oid);

-- Q11-B. Policies that directly reference either admin helper.
select
  schemaname, tablename, policyname, roles, cmd, qual, with_check
from pg_policies
where schemaname = 'public'
  and (
    coalesce(qual, '') ilike '%is_active_admin%'
    or coalesce(qual, '') ilike '%is_kini007_admin%'
    or coalesce(with_check, '') ilike '%is_active_admin%'
    or coalesce(with_check, '') ilike '%is_kini007_admin%'
  )
order by tablename, policyname;

-- Q11-C. Event triggers invoking the RLS auto-enable function.
select
  e.evtname as event_trigger_name,
  e.evtevent as event_name,
  e.evtenabled as enabled_state,
  p.proname as function_name,
  r.rolname as function_owner,
  e.evtfoid::regprocedure as trigger_function
from pg_event_trigger e
join pg_proc p on p.oid = e.evtfoid
join pg_roles r on r.oid = p.proowner
where p.pronamespace = 'public'::regnamespace
order by e.evtname;
