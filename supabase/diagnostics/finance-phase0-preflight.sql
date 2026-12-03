-- KINI007 Finance Phase 0 preflight
-- READ ONLY. Run each SELECT separately in Supabase SQL Editor.
-- Export results as CSV/XLSX and share them after removing sensitive values.
-- Do NOT run any INSERT, UPDATE, DELETE, ALTER, DROP, or CREATE from this file.

-- Q1. Public tables/views and RLS state (includes tables omitted from prior export).
select
  n.nspname as schema_name,
  c.relname as object_name,
  case c.relkind when 'r' then 'table' when 'p' then 'partitioned_table'
       when 'v' then 'view' when 'm' then 'materialized_view'
       when 'f' then 'foreign_table' else c.relkind::text end as object_type,
  c.relrowsecurity as rls_enabled,
  c.relforcerowsecurity as rls_forced
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relkind in ('r','p','v','m','f')
order by c.relkind, c.relname;

-- Q2. All public columns.
select
  table_name, ordinal_position, column_name, data_type,
  udt_name, is_nullable, column_default
from information_schema.columns
where table_schema = 'public'
order by table_name, ordinal_position;

-- Q3. Constraints with full definitions.
select
  n.nspname as schema_name,
  t.relname as table_name,
  con.conname as constraint_name,
  case con.contype when 'p' then 'PRIMARY KEY'
       when 'f' then 'FOREIGN KEY' when 'u' then 'UNIQUE'
       when 'c' then 'CHECK' when 'x' then 'EXCLUSION'
       else con.contype::text end as constraint_type,
  pg_get_constraintdef(con.oid, true) as definition,
  con.convalidated as is_validated
from pg_constraint con
join pg_class t on t.oid = con.conrelid
join pg_namespace n on n.oid = t.relnamespace
where n.nspname = 'public'
order by t.relname, con.contype, con.conname;

-- Q4. Indexes and validity.
select
  schemaname, tablename, indexname, indexdef
from pg_indexes
where schemaname = 'public'
order by tablename, indexname;

-- Q5. RLS policies (metadata only).
select
  schemaname, tablename, policyname, permissive,
  roles, cmd, qual, with_check
from pg_policies
where schemaname = 'public'
order by tablename, policyname;

-- Q6. Public functions, security settings, and execute grants.
-- Review function_definition for embedded secrets before sharing.
select
  n.nspname as schema_name,
  p.proname as function_name,
  pg_get_function_identity_arguments(p.oid) as arguments,
  l.lanname as language,
  p.prosecdef as security_definer,
  coalesce(array_to_string(p.proconfig, ', '), '') as function_settings,
  has_function_privilege('anon', p.oid, 'EXECUTE') as anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_can_execute,
  has_function_privilege('service_role', p.oid, 'EXECUTE') as service_role_can_execute,
  pg_get_functiondef(p.oid) as function_definition
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
join pg_language l on l.oid = p.prolang
where n.nspname = 'public'
  and p.prokind = 'f'
order by p.proname, pg_get_function_identity_arguments(p.oid);

-- Q7. Non-internal triggers.
select
  n.nspname as schema_name,
  c.relname as table_name,
  t.tgname as trigger_name,
  pg_get_triggerdef(t.oid, true) as trigger_definition,
  t.tgenabled as enabled_state
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and not t.tgisinternal
order by c.relname, t.tgname;

-- Q8. Find candidate commerce/payment tables by name.
-- This is a name inventory only; it does not assume that these tables exist.
select table_name
from information_schema.tables
where table_schema = 'public'
  and table_type = 'BASE TABLE'
  and (
    table_name ilike '%order%' or
    table_name ilike '%payout%' or
    table_name ilike '%refund%' or
    table_name ilike '%payment%' or
    table_name ilike '%seller%'
  )
order by table_name;

-- Q9. Confirm products key and indexes specifically.
select
  con.conname,
  case con.contype when 'p' then 'PRIMARY KEY'
       when 'u' then 'UNIQUE' when 'f' then 'FOREIGN KEY'
       else con.contype::text end as constraint_type,
  pg_get_constraintdef(con.oid, true) as definition
from pg_constraint con
join pg_class t on t.oid = con.conrelid
join pg_namespace n on n.oid = t.relnamespace
where n.nspname = 'public'
  and t.relname = 'products'
order by con.contype, con.conname;

select indexname, indexdef
from pg_indexes
where schemaname = 'public' and tablename = 'products'
order by indexname;

-- Q10. Non-sensitive operational counts (run only after confirming table names).
-- These queries return counts/status totals, not customer or payment-reference data.
select 'memberships' as source, status, count(*) as row_count
from public.kini007_memberships
group by status
union all
select 'membership_payments', status, count(*)
from public.kini007_membership_payments
group by status
union all
select 'affiliate_commissions', status, count(*)
from public.affiliate_commissions
group by status
order by source, status;
