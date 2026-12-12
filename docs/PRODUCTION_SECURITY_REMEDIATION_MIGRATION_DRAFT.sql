-- KINI007 Production Security Remediation Migration — REVIEW DRAFT
-- Status: NON-EXECUTABLE TEMPLATE / OWNER APPROVAL REQUIRED
-- Branch: release/production-preparation
--
-- IMPORTANT:
-- 1. This file is a preparation artifact only. Do NOT run against Production.
-- 2. No GRANT/REVOKE or ALTER DEFAULT PRIVILEGES statement below is active.
-- 3. Exact remediation statements must be generated only after frontend/backend
--    call-site review, full ACL/default-ACL capture, and owner approval.
-- 4. Existing public catalogue behavior and authenticated seller/admin workflows
--    must be tested in a non-production environment before Production approval.
--
-- Scope: 11 reviewed tables. This draft intentionally starts with READ-ONLY
-- evidence queries. It does not modify data, schema, grants, policies, or functions.

-- ============================================================================
-- SECTION A — READ-ONLY PRE-FLIGHT: verify object presence and ownership
-- ============================================================================

SELECT
  n.nspname AS schema_name,
  c.relname AS table_name,
  pg_get_userbyid(c.relowner) AS owner,
  c.relrowsecurity AS rls_enabled,
  c.relforcerowsecurity AS force_rls
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relkind IN ('r', 'p')
  AND c.relname IN (
    'products',
    'product_categories',
    'affiliate_clicks',
    'affiliate_commissions',
    'admin_users',
    'stores',
    'seller_profiles',
    'kini007_memberships',
    'kini007_membership_payments',
    'kini007_membership_prices',
    'seller_payment_methods'
  )
ORDER BY c.relname;

-- ============================================================================
-- SECTION B — READ-ONLY: effective/direct table ACL evidence
-- ============================================================================

SELECT
  n.nspname AS schema_name,
  c.relname AS table_name,
  CASE WHEN x.grantee = 0 THEN 'PUBLIC'
       ELSE pg_get_userbyid(x.grantee) END AS grantee,
  pg_get_userbyid(x.grantor) AS grantor,
  x.privilege_type,
  x.is_grantable
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
CROSS JOIN LATERAL aclexplode(
  COALESCE(c.relacl, acldefault('r', c.relowner))
) AS x
WHERE n.nspname = 'public'
  AND c.relkind IN ('r', 'p')
  AND c.relname IN (
    'products',
    'product_categories',
    'affiliate_clicks',
    'affiliate_commissions',
    'admin_users',
    'stores',
    'seller_profiles',
    'kini007_memberships',
    'kini007_membership_payments',
    'kini007_membership_prices',
    'seller_payment_methods'
  )
ORDER BY c.relname, grantee, x.privilege_type;

-- ============================================================================
-- SECTION C — READ-ONLY: owner-specific default privileges
-- ============================================================================

SELECT
  pg_get_userbyid(d.defaclrole) AS object_owner,
  n.nspname AS schema_name,
  d.defaclobjtype AS object_type,
  CASE WHEN x.grantee = 0 THEN 'PUBLIC'
       ELSE pg_get_userbyid(x.grantee) END AS grantee,
  x.privilege_type,
  x.is_grantable
FROM pg_default_acl d
LEFT JOIN pg_namespace n ON n.oid = d.defaclnamespace
CROSS JOIN LATERAL aclexplode(d.defaclacl) AS x
WHERE n.nspname = 'public'
  AND pg_get_userbyid(d.defaclrole) IN ('postgres', 'supabase_admin')
ORDER BY object_owner, object_type, grantee, x.privilege_type;

-- ============================================================================
-- SECTION D — READ-ONLY: RLS policies on the 11 tables
-- ============================================================================

SELECT
  schemaname,
  tablename,
  policyname,
  permissive,
  roles,
  cmd,
  qual,
  with_check
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename IN (
    'products',
    'product_categories',
    'affiliate_clicks',
    'affiliate_commissions',
    'admin_users',
    'stores',
    'seller_profiles',
    'kini007_memberships',
    'kini007_membership_payments',
    'kini007_membership_prices',
    'seller_payment_methods'
  )
ORDER BY tablename, policyname;

-- ============================================================================
-- SECTION E — READ-ONLY: sequences used by scoped tables
-- ============================================================================

SELECT
  ns.nspname AS sequence_schema,
  s.relname AS sequence_name,
  pg_get_userbyid(s.relowner) AS owner,
  tbl.relname AS dependent_table,
  att.attname AS dependent_column
FROM pg_class s
JOIN pg_namespace ns ON ns.oid = s.relnamespace
LEFT JOIN pg_depend dep
  ON dep.objid = s.oid AND dep.deptype IN ('a', 'i')
LEFT JOIN pg_class tbl ON tbl.oid = dep.refobjid
LEFT JOIN pg_attribute att
  ON att.attrelid = tbl.oid AND att.attnum = dep.refobjsubid
WHERE s.relkind = 'S'
  AND ns.nspname = 'public'
  AND tbl.relname IN (
    'products',
    'product_categories',
    'affiliate_clicks',
    'affiliate_commissions',
    'admin_users',
    'stores',
    'seller_profiles',
    'kini007_memberships',
    'kini007_membership_payments',
    'kini007_membership_prices',
    'seller_payment_methods'
  )
ORDER BY tbl.relname, s.relname;

-- ============================================================================
-- SECTION F — REMEDIATION TEMPLATE: INTENTIONALLY COMMENTED OUT
-- ============================================================================
--
-- No blanket REVOKE is supplied here. The observed export suggests broad
-- privileges on the scoped tables, but the correct final statements depend on
-- verified app call sites, object ownership, policies, views, RPCs, sequences,
-- and whether writes occur directly from the browser or only on trusted servers.
--
-- After evidence review, prepare explicit per-table statements in this form:
--
-- BEGIN;
--
-- -- Example shape only; replace with approved, evidence-backed statements:
-- -- REVOKE <specific_privilege_list>
-- --   ON TABLE public.<exact_table>
-- --   FROM <exact_role>;
-- --
-- -- Preserve intended public catalogue reads only after checking the matching
-- -- RLS policy and confirming that the UI relies on direct table SELECT:
-- -- GRANT SELECT ON TABLE public.products TO anon;
-- -- GRANT SELECT ON TABLE public.product_categories TO anon;
--
-- -- Owner-specific default ACL template; do not apply to both owners blindly:
-- -- ALTER DEFAULT PRIVILEGES FOR ROLE <verified_creator_role>
-- --   IN SCHEMA public
-- --   REVOKE <specific_privileges> ON TABLES FROM anon;
--
-- -- Function EXECUTE template; confirm exact signature and callers first:
-- -- REVOKE EXECUTE ON FUNCTION public.<function_name>(<exact_arg_types>)
-- --   FROM anon;
--
-- -- Add rollback statements that restore the exact captured pre-change ACLs.
--
-- COMMIT;
--
-- ============================================================================
-- SECTION G — REQUIRED RELEASE GATES
-- ============================================================================
--
-- [ ] Complete frontend/backend call-site inventory for all 11 tables.
-- [ ] Confirm customer product catalogue policy for anon and authenticated.
-- [ ] Confirm public visibility of stores and membership prices.
-- [ ] Confirm seller profile and seller payment-method column exposure.
-- [ ] Confirm affiliate click ingestion and commission reporting paths.
-- [ ] Confirm membership/payment insert and review RPC call paths.
-- [ ] Capture exact current table, sequence, function, and default ACLs.
-- [ ] Review every policy for permissive/restrictive composition.
-- [ ] Prepare exact rollback statements from captured state.
-- [ ] Test allowed and denied paths in non-production.
-- [ ] Obtain explicit owner approval before any Production execution.
--
-- END: This file contains read-only evidence queries plus commented templates.
-- It does not implement or authorize Production remediation.
