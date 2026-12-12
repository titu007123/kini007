# KINI007 Table Ownership Audit — Supabase Export 03

**Status:** Historical ownership review plus subsequent owner-supplied current-inventory reconciliation  
**Historical source:** Supabase Snippet Untitled query (2)(1).csv (16 rows)  
**Current inventory source:** Supabase Snippet Untitled query (4)(1).csv (15 rows)  
**Schema:** public  
**Current BASE TABLE count:** 15  
**Change control:** The table removal was executed by the owner in Supabase Production; this document update records owner-supplied results only.

## 1. Executive summary

The export identifies 16 ordinary tables in the public schema. All 16 are owned by `postgres`. RLS is enabled on all 16 and FORCE RLS is disabled on all 16.

This confirms a consistent table owner in the supplied result, but it does not show who has effective privileges, whether any role has BYPASSRLS, whether SECURITY DEFINER functions are owned by postgres, or whether owner-run functions and maintenance tasks depend on RLS bypass. Ownership alone is not a reason to enable FORCE RLS.

## 2. Historical ownership inventory (16-table export) — not current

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

## 3. Historical findings and subsequent reconciliation

### Finding A — All 16 tables are postgres-owned

No ownership variation appears in this export. This simplifies owner-specific default-privilege review for these existing tables, but default privileges still need to be checked for every role that creates future objects. The previous audit evidence identified both postgres and supabase_admin as default-privilege owners; this export does not resolve that future-object question.

### Finding B — RLS is enabled, FORCE RLS is disabled

All 16 tables have `rls_enabled = true` and `force_rls = false`. Table owners normally bypass RLS unless FORCE is enabled; roles with BYPASSRLS can also bypass it. The next audit should inspect role attributes and SECURITY DEFINER functions before proposing any FORCE RLS change.

### Finding C — `Samsung Galaxy A55` removed from Production

The historical 16-table export included this unexpected object. The owner later supplied read-only results showing 0 rows, no foreign-key dependencies, no dependent views, no triggers, and one primary-key index. The owner reported executing `DROP TABLE IF EXISTS public.\"Samsung Galaxy A55\" RESTRICT;` and then reported that the verification query returned no rows. A later current-inventory export contains 15 BASE TABLE rows and no longer lists this object. The deletion is owner-reported, not independently verified by the auditor.

### Finding D — Two backup tables exist

`kini007_flat_migration_backup_categories` and `kini007_flat_migration_backup_products` are ordinary postgres-owned tables with RLS enabled. Their retention, policies, grants, and intended restore use remain unknown. Preserve them until the owner confirms whether they are needed and a verified backup/restore plan covers them.

## 4. Reconciliation status

- The prior RLS policy export contained 13 tables and 42 policies.
- The historical ownership export contained 16 ordinary tables; a later owner-supplied current-inventory export contains 15 BASE TABLE rows.
- `Samsung Galaxy A55` is absent from the current inventory after owner-reported DROP and verification.
- The two `kini007_flat_migration_backup_*` tables remain present and require retention, policy, and grant review.
- The current 15-table inventory export provides only names and table types; it does not re-establish ownership, RLS, or FORCE RLS for the remaining tables.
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

## 7. Current inventory — owner-supplied export

The later CSV `Supabase Snippet Untitled query (4)(1).csv` returned 15 rows, all `BASE TABLE`:

| # | Current public table |
|---:|---|
| 1 | `admin_users` |
| 2 | `affiliate_clicks` |
| 3 | `affiliate_commissions` |
| 4 | `kini007_country_categories` |
| 5 | `kini007_flat_migration_backup_categories` |
| 6 | `kini007_flat_migration_backup_products` |
| 7 | `kini007_membership_payments` |
| 8 | `kini007_membership_prices` |
| 9 | `kini007_memberships` |
| 10 | `product_categories` |
| 11 | `products` |
| 12 | `seller_payment_methods` |
| 13 | `seller_profiles` |
| 14 | `stores` |
| 15 | `video_ads` |

This inventory export establishes object names and types only. It does not establish current ownership, RLS, FORCE RLS, grants, policies, row counts, or Storage configuration for the remaining 15 tables.

## 8. Change-control statement

The historical ownership export and current inventory are owner-supplied CSV evidence. The Production table deletion and its verification are owner-reported. The auditor did not independently connect to Supabase or execute SQL. No other Production changes, deployment, or merge to `main` were performed as part of this documentation update.

## 9. Current 15-table RLS and ownership recheck — owner-supplied CSVs

**Sources:** `Supabase Snippet Untitled query (5).csv` and `Supabase Snippet Untitled query (6)(1).csv`  
**Rows in each export:** 15  
**Comparison:** Both exports contain the same 15 rows and identical values.

| Table | Owner | RLS enabled | FORCE RLS |
|---|---|---:|---:|
| admin_users | postgres | Yes | No |
| affiliate_clicks | postgres | Yes | No |
| affiliate_commissions | postgres | Yes | No |
| kini007_country_categories | postgres | Yes | No |
| kini007_flat_migration_backup_categories | postgres | Yes | No |
| kini007_flat_migration_backup_products | postgres | Yes | No |
| kini007_membership_payments | postgres | Yes | No |
| kini007_membership_prices | postgres | Yes | No |
| kini007_memberships | postgres | Yes | No |
| product_categories | postgres | Yes | No |
| products | postgres | Yes | No |
| seller_payment_methods | postgres | Yes | No |
| seller_profiles | postgres | Yes | No |
| stores | postgres | Yes | No |
| video_ads | postgres | Yes | No |

### Interpretation

- The current owner-supplied exports show 15 public tables, all owned by `postgres`.
- RLS is enabled on all 15 tables.
- FORCE RLS is disabled on all 15 tables.
- Both CSV exports agree exactly.
- FORCE RLS being disabled is not, by itself, proof of a vulnerability. Table owners and roles with BYPASSRLS can bypass RLS; role attributes, function ownership, function execution paths, and intended owner operations must be reviewed before proposing FORCE RLS.
- This query does not establish table/column grants, effective privileges, policies, Storage access, or whether SECURITY DEFINER functions are safe.

### Next audit gate

Collect and reconcile the complete current `pg_policies` export for the 15 tables, including `permissive`, `roles`, `cmd`, `qual`, and `with_check`. Do not alter RLS or enable FORCE RLS based on this inventory alone.

This section records owner-supplied evidence. The auditor did not independently connect to Supabase or execute SQL.
