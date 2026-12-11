-- KINI007 Production Schema Reconciliation — READ ONLY
-- Run in Supabase SQL Editor against the intended project.
-- These statements only SELECT catalog metadata. They do not alter schema or data.
-- Do not paste service-role keys or passwords into chat.

-- 1) Confirm project/database identity and current timestamp.
select current_database() as database_name,
       current_user as connected_role,
       current_schema() as current_schema,
       now() as checked_at;

-- 2) Check whether the expected prerequisite/application tables exist.
select n.nspname as schema_name,
       c.relname as object_name,
       c.relkind as object_type,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as rls_forced
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname in ('public','storage','supabase_migrations')
  and c.relname in (
    'products','product_categories','affiliate_clicks','affiliate_commissions',
    'admin_users','stores','seller_profiles','video_ads','objects','buckets',
    'schema_migrations'
  )
order by n.nspname, c.relname;

-- 3) Relevant columns and data types on the application tables.
select table_schema, table_name, ordinal_position, column_name,
       data_type, udt_name, is_nullable, column_default
from information_schema.columns
where table_schema in ('public','storage')
  and table_name in (
    'products','product_categories','affiliate_clicks','affiliate_commissions',
    'admin_users','stores','seller_profiles','video_ads','objects','buckets'
  )
order by table_schema, table_name, ordinal_position;

-- 4) Foreign keys and other constraints on relevant tables.
select n.nspname as schema_name, t.relname as table_name,
       con.conname as constraint_name,
       pg_get_constraintdef(con.oid) as definition
from pg_constraint con
join pg_class t on t.oid = con.conrelid
join pg_namespace n on n.oid = t.relnamespace
where n.nspname = 'public'
  and t.relname in (
    'products','product_categories','affiliate_clicks','affiliate_commissions',
    'admin_users','stores','seller_profiles','video_ads'
  )
order by t.relname, con.contype, con.conname;

-- 5) RLS policies on the relevant public and storage tables.
select schemaname, tablename, policyname, permissive,
       roles, cmd, qual, with_check
from pg_policies
where (schemaname = 'public' and tablename in (
    'products','product_categories','affiliate_clicks','affiliate_commissions',
    'admin_users','stores','seller_profiles','video_ads'
  ))
   or (schemaname = 'storage' and tablename = 'objects')
order by schemaname, tablename, policyname;

-- 6) Triggers on the relevant application tables.
select event_object_schema as schema_name,
       event_object_table as table_name,
       trigger_name, action_timing, event_manipulation,
       action_statement
from information_schema.triggers
where event_object_schema = 'public'
  and event_object_table in (
    'products','product_categories','affiliate_clicks','affiliate_commissions',
    'seller_profiles'
  )
order by event_object_table, trigger_name, event_manipulation;

-- 7) Relevant application functions. Definitions are intentionally not exposed here.
select n.nspname as schema_name, p.proname as function_name,
       pg_get_function_identity_arguments(p.oid) as arguments,
       pg_get_userbyid(p.proowner) as owner,
       p.prosecdef as security_definer
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'is_kini007_admin',
    'kini007_sync_product_category_fields',
    'kini007_set_affiliate_commission_updated_at'
  )
order by p.proname;

-- 8) Storage buckets relevant to the migrations.
select id, name, public, file_size_limit, allowed_mime_types
from storage.buckets
where id in (
  'kini007-media','seller-product-images','seller-product-videos'
)
order by id;

-- 9) Check whether a Supabase migration ledger exists.
-- If this returns NULL, it does not prove that no SQL has ever been applied.
select to_regclass('supabase_migrations.schema_migrations') as supabase_migration_ledger,
       to_regclass('public.schema_migrations') as public_migration_ledger;

-- 10) Indexes on relevant tables.
select schemaname, tablename, indexname, indexdef
from pg_indexes
where schemaname = 'public'
  and tablename in (
    'products','product_categories','affiliate_clicks','affiliate_commissions'
  )
order by tablename, indexname;
