# KINI007 Production Table Privilege Audit — Export 01

**Status:** Read-only review of owner-supplied CSV export  
**Source:** Supabase Snippet Untitled query (9).csv  
**Schema:** public  
**Rows:** 60  
**Objects:** 15 public tables × 4 grantees  
**Change control:** No GRANT/REVOKE or other Production SQL was executed by the auditor.

## 1. Executive summary

The export contains 60 grouped ACL rows: each of the 15 current public tables has an entry for each of these grantees: `anon`, `authenticated`, `postgres`, and `service_role`.

For every one of those 60 rows, the privilege list is identical:

- DELETE
- INSERT
- MAINTAIN
- REFERENCES
- SELECT
- TRIGGER
- TRUNCATE
- UPDATE

`has_grant_option` is false in all 60 rows.

This is a significant privilege-hardening concern because the export reports broad table-level privileges for both client roles (`anon` and `authenticated`) across every public table, including admin, seller, membership, payment, and commission tables. RLS policies can restrict row access for roles subject to RLS, but they do not replace least-privilege table ACLs. In particular, TRUNCATE, REFERENCES, and TRIGGER are not governed by row-level policies in the same way as ordinary row operations. Do not assume RLS neutralizes these table privileges.

## 2. Table coverage

All 15 tables in the current inventory are present:

1. `admin_users`
2. `affiliate_clicks`
3. `affiliate_commissions`
4. `kini007_country_categories`
5. `kini007_flat_migration_backup_categories`
6. `kini007_flat_migration_backup_products`
7. `kini007_membership_payments`
8. `kini007_membership_prices`
9. `kini007_memberships`
10. `product_categories`
11. `products`
12. `seller_payment_methods`
13. `seller_profiles`
14. `stores`
15. `video_ads`

Each table is reported as owned by `postgres`.

## 3. Privilege matrix

| Grantee | Tables covered | Privileges reported on every table | Grant option |
|---|---:|---|---:|
| anon | 15/15 | DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE | No |
| authenticated | 15/15 | DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE | No |
| postgres | 15/15 | DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE | No |
| service_role | 15/15 | DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE | No |

The export is internally consistent: 60 rows, 15 unique tables, and exactly 15 rows per grantee. The same eight privileges and false grant-option value appear in every row.

## 4. Risk interpretation

### Critical review priority — client roles have broad table ACLs

The presence of DELETE, UPDATE, INSERT, and SELECT for `anon` and `authenticated` on all 15 tables is broader than a least-privilege design would normally require. Whether a request can actually succeed also depends on RLS, column privileges, constraints, triggers, function behavior, and the API role used. However, broad ACLs enlarge the impact of any RLS policy mistake, SECURITY DEFINER flaw, or privileged execution path.

### Special attention — TRUNCATE, REFERENCES, TRIGGER, MAINTAIN

These privileges are not ordinary row-level CRUD operations. RLS is not a substitute for restricting them. Their presence for client roles requires immediate validation against actual ACL state and the Supabase/PostgreSQL execution paths available to those roles.

### Financial and identity tables

The same broad privileges are reported for:
- `affiliate_commissions`
- `kini007_membership_payments`
- `kini007_memberships`
- `seller_payment_methods`
- `seller_profiles`
- `admin_users`

These tables contain or may contain financial, account, identity, or authorization-related records. Keep their client access narrowly scoped to required operations and rows/columns.

### Backup tables

The same broad privilege set is reported for:
- `kini007_flat_migration_backup_categories`
- `kini007_flat_migration_backup_products`

These backup tables should not be exposed to client roles unless a documented application requirement exists. Their retention and restore purpose should be confirmed before changing access.

## 5. Important limitations

This CSV reports grouped table-level ACL entries from the query used. It does not establish:
- column-level grants;
- effective privileges inherited through role membership or role attributes;
- whether roles have BYPASSRLS;
- view or materialized-view privileges;
- sequence privileges;
- function EXECUTE privileges or SECURITY DEFINER behavior;
- Storage bucket/object policies;
- whether the application relies on any specific client-side operation currently enabled by these grants;
- whether the reported ACLs are direct grants or how default privileges will affect future objects.

The export should be cross-checked with direct `relacl` inspection and targeted `has_table_privilege` checks for the client roles. The query's use of `aclexplode(COALESCE(relacl, acldefault(...)))` should be documented when comparing the result to raw ACL values.

## 6. Remediation plan — draft only, not executable approval

1. Inventory every frontend/API operation by table and role, including public product/category reads, anonymous affiliate click INSERT, seller-owned operations, admin operations, and membership/payment flows.
2. Confirm whether the API uses `anon`, `authenticated`, or `service_role` for each path. The service-role key must never be exposed in browser code.
3. Remove client-role privileges that are not required, prioritizing `TRUNCATE`, `REFERENCES`, `TRIGGER`, and `MAINTAIN`, after verifying no application or migration workflow depends on them.
4. Restrict sensitive tables to the minimum required operations. Preserve narrowly scoped seller-owned access and admin-only workflows.
5. Keep anonymous `affiliate_clicks` INSERT only if the direct browser ingestion design remains; narrow it to the required insert columns and policy/constraint checks. Do not remove it until an alternative endpoint is deployed and verified.
6. Preserve public active catalogue reads and public category reads where required by the storefront.
7. Keep backup tables inaccessible to client roles unless a documented feature requires access.
8. Review and separately adjust default privileges for every object-creating role so future tables do not inherit broad client grants.
9. Prepare a reviewed migration for a non-production environment first; verify storefront, seller, admin, membership, payment, affiliate, and media workflows before considering Production.

No blanket REVOKE statement is provided here because the application dependency map and effective privilege paths are not yet fully reconciled.

## 7. Next read-only evidence

Run a focused privilege check for the client roles on all current public tables, and export the result:

```sql
SELECT
    t.table_name,
    r.role_name,
    has_table_privilege(r.role_name, format('%I.%I', t.table_schema, t.table_name), 'SELECT') AS can_select,
    has_table_privilege(r.role_name, format('%I.%I', t.table_schema, t.table_name), 'INSERT') AS can_insert,
    has_table_privilege(r.role_name, format('%I.%I', t.table_schema, t.table_name), 'UPDATE') AS can_update,
    has_table_privilege(r.role_name, format('%I.%I', t.table_schema, t.table_name), 'DELETE') AS can_delete,
    has_table_privilege(r.role_name, format('%I.%I', t.table_schema, t.table_name), 'TRUNCATE') AS can_truncate,
    has_table_privilege(r.role_name, format('%I.%I', t.table_schema, t.table_name), 'REFERENCES') AS can_references,
    has_table_privilege(r.role_name, format('%I.%I', t.table_schema, t.table_name), 'TRIGGER') AS can_trigger
FROM information_schema.tables t
CROSS JOIN (VALUES ('anon'), ('authenticated'), ('service_role')) AS r(role_name)
WHERE t.table_schema = 'public'
  AND t.table_type = 'BASE TABLE'
ORDER BY t.table_name, r.role_name;
```

Also export column-level grants and role attributes (including BYPASSRLS) before finalizing a remediation migration.

## 8. Change-control statement

This audit is based on the owner-supplied CSV. The auditor did not independently connect to Supabase. No Production privileges, policies, data, functions, Storage configuration, deployment, or main branch content were modified. This document is a finding and remediation plan, not authorization to execute SQL.


## 9. Effective table privilege verification — owner-supplied CSV

**Source:** `Supabase Snippet Untitled query (10)(1).csv`  
**Rows:** 45  
**Coverage:** 15 public tables × 3 client/API roles (`anon`, `authenticated`, `service_role`).

The effective privilege check returned `true` for every tested privilege on every table for all three roles:

- SELECT
- INSERT
- UPDATE
- DELETE
- TRUNCATE
- REFERENCES
- TRIGGER

Coverage is complete for the 15 tables and 3 roles: 45 rows total, 15 rows per role. No `false` value appears in the seven tested privilege columns.

### Interpretation

This confirms that the tested roles have effective table-level privileges for all seven tested operations on all 15 public tables, according to the supplied `has_table_privilege` results. This is stronger evidence than the earlier grouped ACL export alone.

The check does not test `MAINTAIN`, column-level privileges, sequence privileges, schema CREATE, function EXECUTE, role attributes, Storage access, or whether each operation is ultimately permitted by RLS, constraints, triggers, and application logic. In particular, RLS can still filter row-level SELECT/INSERT/UPDATE/DELETE behavior, but does not neutralize TRUNCATE, TRIGGER, or REFERENCES privileges.

### Priority and remediation constraint

Treat broad client-role table privileges as a high-priority least-privilege issue. Do not issue blanket REVOKE statements: public storefront reads and anonymous affiliate click insertion are known application paths, and authenticated seller/admin/membership operations require a table-by-table dependency map. First identify the source of these effective privileges (direct grants, PUBLIC grants, role membership, or other ACL paths), inspect column-level grants and default privileges, and reconcile each table's required operations with frontend/API call sites. Then prepare a narrowly scoped migration for a non-production environment.

This evidence is owner-supplied. The auditor did not independently connect to Supabase or execute any privilege changes.
