-- KINI007 Q6 Supplemental — function owner, ACL and policy dependency review
-- READ ONLY. Run each SELECT separately in Supabase Staging SQL Editor.
-- Do not run permission changes from this diagnostic.
--
-- S1. Function owner, SECURITY DEFINER, search_path and effective ACL.
select
  n.nspname as schema_name,
  p.proname as function_name,
  pg_get_function_identity_arguments(p.oid) as arguments,
  r.rolname as function_owner,
  p.prosecdef as security_definer,
  coalesce(array_to_string(p.proconfig, ', '), '') as function_settings,
  coalesce(array_to_string(p.proacl, ', '), 'NULL (default privileges apply)') as explicit_acl,
  has_function_privilege('anon', p.oid, 'EXECUTE') as anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_can_execute,
  has_function_privilege('service_role', p.oid, 'EXECUTE') as service_role_can_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
join pg_roles r on r.oid = p.proowner
where n.nspname = 'public' and p.prokind = 'f'
order by p.proname, pg_get_function_identity_arguments(p.oid);

-- S2. Which public RLS policies call either admin helper?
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

-- S3. Trigger functions and their attached triggers.
select
  tn.nspname as table_schema,
  tc.relname as table_name,
  t.tgname as trigger_name,
  pn.nspname as function_schema,
  p.proname as function_name,
  pg_get_function_identity_arguments(p.oid) as arguments,
  p.prosecdef as security_definer,
  coalesce(array_to_string(p.proconfig, ', '), '') as function_settings
from pg_trigger t
join pg_class tc on tc.oid = t.tgrelid
join pg_namespace tn on tn.oid = tc.relnamespace
join pg_proc p on p.oid = t.tgfoid
join pg_namespace pn on pn.oid = p.pronamespace
where not t.tgisinternal and tn.nspname = 'public'
order by tc.relname, t.tgname;

-- S4. Functions that can be invoked directly as ordinary RPCs.
-- Trigger-returning functions are identified separately; PostgreSQL trigger
-- functions cannot be invoked as ordinary SQL/RPC functions.
select
  p.proname as function_name,
  pg_get_function_identity_arguments(p.oid) as arguments,
  p.prorettype::regtype as return_type,
  p.prorettype = 'trigger'::regtype as is_trigger_function,
  p.prosecdef as security_definer,
  has_function_privilege('anon', p.oid, 'EXECUTE') as anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_can_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.prokind = 'f'
order by p.proname;
