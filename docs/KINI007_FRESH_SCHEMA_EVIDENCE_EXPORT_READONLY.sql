-- KINI007 Fresh Schema Evidence Export — READ ONLY
-- Run in Supabase SQL Editor against the intended project.
-- Every statement is SELECT-only / catalog inspection. No DDL, DML, GRANT, REVOKE or settings changes.
-- Export each result grid as CSV. Do not export customer data or secrets.
-- Run against the intended Production project only for metadata inspection; this script does not change Production.

-- 1. Project/database identity and timestamp.
select current_database() as database_name,
       current_user as connected_role,
       current_schema() as current_schema,
       now() as checked_at,
       version() as postgres_version;

-- 2. All public relations (tables, partitioned tables, views, materialized views, sequences, foreign tables).
select n.nspname as schema_name,
       c.relname as object_name,
       case c.relkind
         when 'r' then 'BASE TABLE'
         when 'p' then 'PARTITIONED TABLE'
         when 'v' then 'VIEW'
         when 'm' then 'MATERIALIZED VIEW'
         when 'S' then 'SEQUENCE'
         when 'f' then 'FOREIGN TABLE'
         else c.relkind::text
       end as object_type,
       pg_get_userbyid(c.relowner) as owner,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as rls_forced,
       obj_description(c.oid, 'pg_class') as object_comment
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relkind in ('r','p','v','m','S','f')
order by object_type, c.relname;

-- 3. Every column in every public table/view/materialized view.
select table_schema, table_name, ordinal_position, column_name,
       data_type, udt_schema, udt_name, is_nullable,
       column_default, character_maximum_length,
       numeric_precision, numeric_scale, datetime_precision
from information_schema.columns
where table_schema = 'public'
order by table_name, ordinal_position;

-- 4. Primary, foreign, unique, check and exclusion constraints for all public tables.
select ns.nspname as schema_name,
       tbl.relname as table_name,
       con.conname as constraint_name,
       case con.contype
         when 'p' then 'PRIMARY KEY'
         when 'f' then 'FOREIGN KEY'
         when 'u' then 'UNIQUE'
         when 'c' then 'CHECK'
         when 'x' then 'EXCLUSION'
         else con.contype::text
       end as constraint_type,
       pg_get_constraintdef(con.oid, true) as definition,
       con.convalidated as is_validated
from pg_constraint con
join pg_class tbl on tbl.oid = con.conrelid
join pg_namespace ns on ns.oid = tbl.relnamespace
where ns.nspname = 'public'
order by tbl.relname, constraint_type, con.conname;

-- 5. All indexes on public tables.
select schemaname, tablename, indexname, indexdef
from pg_indexes
where schemaname = 'public'
order by tablename, indexname;

-- 6. All RLS policies on public tables and Storage objects.
select schemaname, tablename, policyname, permissive,
       roles, cmd, qual, with_check
from pg_policies
where schemaname in ('public','storage')
order by schemaname, tablename, policyname;

-- 7. All triggers on public tables; includes trigger function identity.
select event_object_schema as schema_name,
       event_object_table as table_name,
       trigger_name, action_timing, event_manipulation,
       action_orientation, action_condition, action_statement
from information_schema.triggers
where event_object_schema = 'public'
order by event_object_table, trigger_name, event_manipulation;

-- 8. Public functions/procedures: identity, owner, security mode, volatility, config/search_path, ACL.
select n.nspname as schema_name,
       p.proname as routine_name,
       pg_get_function_identity_arguments(p.oid) as identity_arguments,
       case p.prokind when 'p' then 'PROCEDURE' when 'f' then 'FUNCTION'
            when 'a' then 'AGGREGATE' when 'w' then 'WINDOW' else p.prokind::text end as routine_kind,
       pg_get_userbyid(p.proowner) as owner,
       p.prosecdef as security_definer,
       p.provolatile as volatility,
       p.proconfig as function_settings,
       p.proacl as routine_acl
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
order by p.proname, identity_arguments;

-- 9. Full definitions for public functions/procedures. Review before sharing; definitions should not contain secrets.
select n.nspname as schema_name,
       p.proname as routine_name,
       pg_get_function_identity_arguments(p.oid) as identity_arguments,
       pg_get_functiondef(p.oid) as definition
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.prokind in ('f','p')
order by p.proname, identity_arguments;

-- 10. Table-level grants visible through information_schema.
select grantee, table_schema, table_name, privilege_type, is_grantable
from information_schema.role_table_grants
where table_schema = 'public'
order by table_name, grantee, privilege_type;

-- 11. Column-level grants visible through information_schema.
select grantee, table_schema, table_name, column_name,
       privilege_type, is_grantable
from information_schema.column_privileges
where table_schema = 'public'
order by table_name, column_name, grantee, privilege_type;

-- 12. Sequence privileges in public schema.
select n.nspname as schema_name,
       c.relname as sequence_name,
       pg_get_userbyid(c.relowner) as owner,
       has_sequence_privilege('anon', c.oid, 'USAGE') as anon_usage,
       has_sequence_privilege('anon', c.oid, 'SELECT') as anon_select,
       has_sequence_privilege('authenticated', c.oid, 'USAGE') as authenticated_usage,
       has_sequence_privilege('authenticated', c.oid, 'SELECT') as authenticated_select,
       has_sequence_privilege('service_role', c.oid, 'USAGE') as service_role_usage,
       has_sequence_privilege('service_role', c.oid, 'SELECT') as service_role_select
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind = 'S'
order by c.relname;

-- 13. Storage bucket metadata (not file/object contents).
select id, name, owner, created_at, updated_at, public,
       file_size_limit, allowed_mime_types
from storage.buckets
order by id;

-- 14. Storage policy definitions are included in query 6 (storage.objects).
-- Check migration ledger existence only; absence does not prove no manual SQL was run.
select to_regclass('supabase_migrations.schema_migrations') as supabase_migration_ledger,
       to_regclass('public.schema_migrations') as public_migration_ledger;

-- 15. Check presence of likely order/payment/finance objects without assuming their names.
select table_schema, table_name, table_type
from information_schema.tables
where table_schema in ('public')
  and (
    table_name ilike '%order%' or table_name ilike '%payment%'
    or table_name ilike '%payout%' or table_name ilike '%refund%'
    or table_name ilike '%finance%' or table_name ilike '%journal%'
    or table_name ilike '%transaction%' or table_name ilike '%settlement%'
  )
order by table_name;

-- END: read-only metadata export.
