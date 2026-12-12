# KINI007 RLS Enabled / Forced Audit — Supabase Export 02

**Status:** Read-only review of owner-supplied CSV export  
**Source file:** Supabase Snippet Untitled query (1)(1).csv  
**Schema:** public  
**Rows returned:** 16  
**Change control:** No SQL was executed and no Production settings were changed.

## 1. Executive summary

The export contains 16 public-schema table rows. RLS is enabled on all 16 rows (`rls_enabled = true`). FORCE ROW LEVEL SECURITY is disabled on all 16 (`force_rls = false`).

This is not, by itself, proof of a security vulnerability. PostgreSQL table owners normally bypass RLS unless FORCE ROW LEVEL SECURITY is enabled; roles with BYPASSRLS can also bypass it. Whether FORCE should be enabled depends on ownership, function behavior, migration processes, and operational requirements. Do not enable FORCE globally without testing.

## 2. Exact export results

| Table | RLS enabled | FORCE RLS |
|---|---:|---:|
| Samsung Galaxy A55 | Yes | No |
| admin_users | Yes | No |
| affiliate_clicks | Yes | No |
| affiliate_commissions | Yes | No |
| kini007_country_categories | Yes | No |
| kini007_flat_migration_backup_categories | Yes | No |
| kini007_flat_migration_backup_products | Yes | No |
| kini007_membership_payments | Yes | No |
| kini007_membership_prices | Yes | No |
| kini007_memberships | Yes | No |
| product_categories | Yes | No |
| products | Yes | No |
| seller_payment_methods | Yes | No |
| seller_profiles | Yes | No |
| stores | Yes | No |
| video_ads | Yes | No |

## 3. Findings

### Finding A — RLS is enabled on every returned table

No returned row has `rls_enabled = false`. This is positive evidence for the RLS enablement layer across the 16 objects returned by the query.

### Finding B — FORCE RLS is disabled on every returned table

All 16 rows have `force_rls = false`. Table owners can normally bypass RLS unless FORCE is enabled. This is a separate control from whether RLS is enabled for ordinary application roles.

Do not automatically set FORCE RLS on every table. First identify each table owner, SECURITY DEFINER function owner, migration role, service role/BYPASSRLS usage, and whether any owner-run maintenance workflow relies on bypass behavior. Then test any proposed FORCE change in a non-production environment.

### Finding C — Two backup tables are present in the public schema

The export includes `kini007_flat_migration_backup_categories` and `kini007_flat_migration_backup_products`. RLS is enabled on both, but FORCE is disabled. Their data sensitivity, owner, grants, policies, retention period, and intended use have not yet been established. Confirm whether these backups are still needed and whether any API role can access them. Do not drop or truncate them as part of this audit.

### Finding D — An unexpected table name appears

The export includes a public-schema table named `Samsung Galaxy A55`. The result alone does not establish whether it is a real table, an accidental import, or a test artifact. Verify its object type, owner, row count, grants, policies, and business purpose before deciding whether it should remain. Do not delete it based only on its name.

## 4. Reconciliation with the previous RLS policy export

The previous policy CSV contained policies for 13 public tables. This RLS-status export contains 16 table rows, including the two backup tables and `Samsung Galaxy A55`. The policy export and this status export therefore do not describe exactly the same object set. A complete policy export should be reconciled against all 16 rows, especially the three additional objects.

## 5. Next read-only evidence query

Run this query to identify table ownership and object type for the 16 returned public tables:

```sql
select n.nspname as schema_name,
       c.relname as object_name,
       case c.relkind
         when 'r' then 'ordinary table'
         when 'p' then 'partitioned table'
         when 'v' then 'view'
         when 'm' then 'materialized view'
         when 'f' then 'foreign table'
         else c.relkind::text
       end as object_type,
       pg_get_userbyid(c.relowner) as owner,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as force_rls
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relkind in ('r','p','v','m','f')
order by c.relname;
```

This is a read-only SELECT. Export the complete result as CSV. It will help establish ownership and distinguish tables from views, but it will not by itself establish effective privileges.

## 6. Current security audit status

- RLS enabled status: all 16 returned rows are enabled.
- FORCE RLS status: disabled on all 16; impact requires owner/role review.
- Policy coverage: previous export showed 13 tables; reconcile against the 16-object inventory.
- Backup tables: purpose and exposure unverified.
- Unexpected object `Samsung Galaxy A55`: purpose and exposure unverified.
- Effective grants, column ACLs, Storage policies, function ACLs, and BYPASSRLS/ownership still require separate evidence.

## 7. Change-control statement

This report is based only on the uploaded CSV and the previously documented policy export. No FORCE RLS setting, policy, grant, table, data, deployment, or main branch content was modified. This report is not authorization to execute remediation SQL.