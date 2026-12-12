-- KINI007 Production column-level privilege audit
-- READ ONLY. Run in Supabase SQL Editor and export the complete result.
-- This inspects column ACL entries for client/API roles; it does not modify grants.

SELECT
    table_name,
    column_name,
    grantee,
    privilege_type,
    is_grantable
FROM information_schema.column_privileges
WHERE table_schema = 'public'
  AND grantee IN ('anon', 'authenticated', 'service_role')
ORDER BY table_name, column_name, grantee, privilege_type;

-- Companion: show actual public table columns for sensitive-table review.
-- This helps identify sensitive fields even where no column-specific grant exists.
SELECT
    table_name,
    ordinal_position,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN (
      'admin_users',
      'seller_profiles',
      'seller_payment_methods',
      'kini007_membership_payments',
      'kini007_memberships',
      'affiliate_commissions'
  )
ORDER BY table_name, ordinal_position;
