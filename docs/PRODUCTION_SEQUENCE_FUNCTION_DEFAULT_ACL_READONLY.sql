-- KINI007 Production sequence, function EXECUTE, and default ACL audit
-- READ ONLY: no grants, functions, or data are modified.

-- 1. Effective sequence privileges for client/API roles.
-- Uses PostgreSQL privilege-check functions; avoids non-existent information_schema views.
SELECT
    n.nspname AS sequence_schema,
    c.relname AS sequence_name,
    roles.role_name AS grantee,
    has_sequence_privilege(roles.role_name, c.oid, 'USAGE') AS has_usage,
    has_sequence_privilege(roles.role_name, c.oid, 'SELECT') AS has_select,
    has_sequence_privilege(roles.role_name, c.oid, 'UPDATE') AS has_update
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
CROSS JOIN (
    VALUES ('anon'::text), ('authenticated'::text), ('service_role'::text)
) AS roles(role_name)
WHERE c.relkind = 'S'
  AND n.nspname = 'public'
ORDER BY c.relname, roles.role_name;

-- 2. Function/procedure EXECUTE privileges visible through information_schema
SELECT
    routine_schema,
    routine_name,
    specific_name,
    grantee,
    privilege_type,
    is_grantable
FROM information_schema.routine_privileges
WHERE routine_schema = 'public'
  AND grantee IN ('anon', 'authenticated', 'service_role')
ORDER BY routine_name, specific_name, grantee;

-- 3. Security-relevant function metadata
SELECT
    p.oid::regprocedure AS function_signature,
    pg_get_userbyid(p.proowner) AS function_owner,
    p.prosecdef AS security_definer,
    p.proconfig AS function_config,
    p.proacl AS function_acl
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
ORDER BY p.proname, p.oid::regprocedure::text;

-- 4. Default privileges for objects created in public schema
SELECT
    pg_get_userbyid(d.defaclrole) AS object_creator,
    n.nspname AS schema_name,
    d.defaclobjtype AS object_type,
    d.defaclacl AS default_acl
FROM pg_default_acl d
LEFT JOIN pg_namespace n ON n.oid = d.defaclnamespace
WHERE n.nspname = 'public'
ORDER BY object_creator, object_type;


-- 5. Read function definitions for security review.
-- Review output before sharing; definitions may contain implementation details.
SELECT
    p.oid::regprocedure AS function_signature,
    pg_get_userbyid(p.proowner) AS function_owner,
    p.prosecdef AS security_definer,
    p.proconfig AS function_config,
    pg_get_functiondef(p.oid) AS function_definition
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname IN (
      'is_active_admin',
      'is_kini007_admin',
      'kini007_review_membership_payment',
      'kini007_set_affiliate_commission_updated_at',
      'kini007_sync_product_category_fields',
      'kini007_validate_membership_insert',
      'kini007_validate_payment_insert',
      'update_product_price_timestamp'
  )
ORDER BY p.proname, p.oid::regprocedure::text;
