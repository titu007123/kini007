# KINI007 Table Ownership Audit — Supabase Export 03

**Status:** Read-only review of owner-supplied CSV export  
**Source file:** Supabase Snippet Untitled query (2)(1).csv  
**Schema:** public  
**Rows returned:** 16  
**Change control:** No SQL was executed; no Production changes were made.

## 1. Executive summary

The export identifies 16 ordinary tables in the public schema. All 16 are owned by `postgres`. RLS is enabled on all 16 and FORCE RLS is disabled on all 16.

This confirms a consistent table owner in the supplied result, but it does not show who has effective privileges, whether any role has BYPASSRLS, whether SECURITY DEFINER functions are owned by postgres, or whether owner-run functions and maintenance tasks depend on RLS bypass. Ownership alone is not a reason to enable FORCE RLS.

## 2. Exact inventory

| Object | Type | Owner | RLS | FORCE RLS |
|---|---|---|---:|---:|
| Samsung Galaxy A55 | ordinary table | postgres | Yes | No |
| admin_users | ordinary table | postgres | Yes | No |
| affiliate_clicks | ordinary table | postgres | Yes | No |
| affiliate_commissions | ordinary table | postgres | Yes | No |
| kini007_country_categories | ordinary table | postgres | Yes | No |
| kini007_flat_migration_backup_categories | ordinary table | postgres | Yes | No |
| kini007_flat_migration_backup_products | ordinary table | postgres | Yes | No |
| kini007_membership_payments | ordinary table | postgres | Yes | No |
| kini007_membership_prices | ordinary table | postgres | Yes | No |
| kini007_memberships | ordinary table | postgres | Yes | No |
| product_categories | ordinary table | postgres | Yes | No |
| products | ordinary table | postgres | Yes | No |
| seller_payment_methods | ordinary table | postgres | Yes | No |
| seller_profiles | ordinary table | postgres | Yes | No |
| stores | ordinary table | postgres | Yes | No |
| video_ads | ordinary table | postgres | Yes | No |

## 3. Findings

### Finding A — All 16 tables are postgres-owned

No ownership variation appears in this export. This simplifies owner-specific default-privilege review for these existing tables, but default privileges still need to be checked for every role that creates future objects. The previous audit evidence identified both postgres and supabase_admin as default-privilege owners; this export does not resolve that future-object question.

### Finding B — RLS is enabled, FORCE RLS is disabled

All 16 tables have `rls_enabled = true` and `force_rls = false`. Table owners normally bypass RLS unless FORCE is enabled; roles with BYPASSRLS can also bypass it. The next audit should inspect role attributes and SECURITY DEFINER functions before proposing any FORCE RLS change.

### Finding C — Unexpected table `Samsung Galaxy A55`

The object is confirmed by this export as an ordinary public table owned by postgres, with RLS enabled and FORCE RLS disabled. Its business purpose, columns, row count, policies, and grants remain unknown. Do not drop, truncate, rename, or expose it until its origin and data sensitivity are established.

### Finding D — Two backup tables exist

`kini007_flat_migration_backup_categories` and `kini007_flat_migration_backup_products` are ordinary postgres-owned tables with RLS enabled. Their retention, policies, grants, and intended restore use remain unknown. Preserve them until the owner confirms whether they are needed and a verified backup/restore plan covers them.

## 4. Reconciliation status

- The prior RLS policy export contained 13 tables and 42 policies.
- This ownership export contains 16 ordinary tables.
- Three objects need explicit reconciliation: `Samsung Galaxy A55` and the two `kini007_flat_migration_backup_*` tables.
- All 16 objects are postgres-owned and RLS-enabled.
- No evidence in this file establishes table grants, column grants, function ACLs, Storage policies, or BYPASSRLS role membership.

## 5. Next read-only query — direct table privileges

Run the following SELECT to list direct table-level grants on all public tables. It reports ACL entries, not every possible effective privilege inherited through role membership or ownership; we will review those separately.

```sql
select
    n.nspname as schema_name,
    c.relname as table_name,
    pg_get_userbyid(c.relowner) as table_owner,
    case when x.grantee = 0 then 'PUBLIC' else pg_get_userbyid(x.grantee) end as grantee,
    x.privilege_type,
    x.is_grantable
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
cross join lateral aclexplode(coalesce(c.relacl, acldefault('r', c.relowner))) as x
where n.nspname = 'public'
  and c.relkind in ('r','p')
order by c.relname, grantee, x.privilege_type;
```

Export the complete result as CSV. If the output is large, use the SQL Editor download/export function rather than copying only the visible rows.

## 6. Subsequent Production change — Samsung Galaxy A55 removal

**Status:** Owner-authorized Production table deletion; owner-reported SQL execution and verification result. This event occurred after the 16-table export above, so the inventory in Section 2 is a historical snapshot, not the current inventory.

The owner explicitly authorized permanent deletion of `public."Samsung Galaxy A55"`. Before deletion, owner-supplied query results showed: 0 rows; no foreign-key dependencies; no dependent views; no triggers; and one primary-key index (`Samsung Galaxy A55_pkey`). The owner then reported successful execution of:

```sql
DROP TABLE IF EXISTS public."Samsung Galaxy A55" RESTRICT;
```

The owner subsequently reported that the verification query against `pg_tables` returned `Success. No rows returned`, confirming the table was no longer listed in the public schema at verification time. No CASCADE was used. The primary-key index would be removed automatically with its table.

This is an owner-reported execution and verification record; the auditor did not independently connect to Supabase. The original export's RLS/ownership facts remain historical evidence only for this removed object.

## 7. Change-control statement

This report is based only on the uploaded ownership CSV and previously recorded audit exports. No table ownership, RLS setting, FORCE RLS setting, grant, policy, data, deployment, or main branch content was modified. This is not authorization to execute remediation SQL.