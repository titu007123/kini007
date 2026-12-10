-- KINI007 Finance Phase 1 post-deployment verification
-- READ ONLY. Run each SELECT separately in the approved Supabase STAGING project.
-- Do not run this against Production as part of Phase 1.
-- Expected finance tables: 9. Browser roles must have no finance schema USAGE
-- and no finance function EXECUTE. service_role may execute post_journal only.

-- P1. Finance objects and RLS flags. Expect exactly nine rows, all true/true.
select c.relname as table_name,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as rls_forced
from pg_catalog.pg_class c
join pg_catalog.pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'finance' and c.relkind = 'r'
order by c.relname;

-- P2. Schema access. anon and authenticated should both be false.
select
  has_schema_privilege('anon', 'finance', 'USAGE') as anon_usage,
  has_schema_privilege('authenticated', 'finance', 'USAGE') as authenticated_usage,
  has_schema_privilege('service_role', 'finance', 'USAGE') as service_role_usage;

-- P3. Function execution. anon/authenticated should be false for every finance function.
-- service_role should be true only for finance.post_journal(uuid, uuid).
select p.proname,
       pg_catalog.pg_get_function_identity_arguments(p.oid) as arguments,
       p.prosecdef as security_definer,
       coalesce(array_to_string(p.proconfig, ', '), '') as function_settings,
       has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute,
       has_function_privilege('service_role', p.oid, 'EXECUTE') as service_role_execute
from pg_catalog.pg_proc p
join pg_catalog.pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'finance'
order by p.proname, pg_catalog.pg_get_function_identity_arguments(p.oid);

-- P4. Direct mutation privileges. All four boolean columns should be false.
select
  has_table_privilege('service_role', 'finance.journals', 'UPDATE') as journals_update,
  has_table_privilege('service_role', 'finance.journal_lines', 'UPDATE') as journal_lines_update,
  has_table_privilege('service_role', 'finance.audit_log', 'UPDATE') as audit_log_update,
  has_table_privilege('service_role', 'finance.audit_log', 'DELETE') as audit_log_delete;

-- P5. Trigger inventory. Expect journal header, journal line, and audit append-only triggers.
select c.relname as table_name, t.tgname as trigger_name,
       pg_catalog.pg_get_triggerdef(t.oid, true) as trigger_definition,
       t.tgenabled as enabled_state
from pg_catalog.pg_trigger t
join pg_catalog.pg_class c on c.oid = t.tgrelid
join pg_catalog.pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'finance' and not t.tgisinternal
order by c.relname, t.tgname;

-- P6. Finance schema ownership and default privileges (review-only).
select n.nspname as schema_name, r.rolname as schema_owner
from pg_catalog.pg_namespace n
join pg_catalog.pg_roles r on r.oid = n.nspowner
where n.nspname = 'finance';
