# KINI007 Production Security Evidence Reconciliation

**Status:** Preparation-only evidence review; no Production changes  
**Source branch audited:** main at commit 690e415319be3e7f05c7272f8a4b1f0fb7761646  
**Preparation branch:** release/production-preparation  
**Inputs:** Repository SQL/JavaScript files plus database query exports and screenshots previously supplied by the project owner. No live Supabase connection or SQL execution was performed in this review.

## 1. Executive summary

The repository contains partial setup scripts for catalogue, admin, seller uploads, affiliate commissions, and video ads. It does not contain a single complete, ordered, authoritative migration history for all current application tables and policies. Several access paths found in browser code are not represented by the inspected SQL files.

An executable Production GRANT/REVOKE or RLS remediation migration is still premature. The next safe deliverable is an evidence gap register and a controlled decision list.

Confirmed reconciliation points:
1. The public storefront reads active products and categories and posts affiliate clicks directly with the publishable key.
2. SQL source includes policies for public category reads, admin catalogue writes, seller-owned product operations, public media reads, and owner-folder uploads for seller product images/videos.
3. SQL source includes a video_ads table, public scheduled-ad read policy, and admin-managed policy.
4. The commission SQL grants authenticated SELECT/INSERT/UPDATE; a separate SQL file adds admin-only DELETE policy. The analytics UI uses UPSERT, SELECT, UPDATE, and DELETE.
5. Seller registration uploads identity documents to Storage bucket seller-identity-documents, but the inspected repository SQL files do not define that bucket or its Storage policies.
6. Earlier user-supplied database exports indicated broad direct table privileges and broad owner-specific default privileges. These are export findings, not independently re-queried in this review.

## 2. Repository SQL-to-application reconciliation

| Object / control | Repository evidence | Application evidence | Reconciliation status |
|---|---|---|---|
| products | supabase-admin-setup.sql adds admin write policies; seller-marketplace-setup.sql adds seller-owned CRUD policies | Storefront reads active rows; admin CRUD; seller CRUD | Partial. Inspect all live policies together, including restrictive membership policies and policy composition |
| product_categories | enterprise-category-system.sql and supabase-advanced-products-video-ads.sql define public active reads and admin management | Storefront/seller read; admin insert/update/delete | Partial. Two SQL scripts overlap and drop/recreate named policies; compare live policy set and migration order |
| affiliate_clicks | involve-asia-click-subid.sql only adds click_ref; no inspected repository SQL creates the table or its RLS policies | Public page inserts click; analytics admin reads | Gap. Need canonical table/policy source and live policy export. Anonymous INSERT must be narrowly constrained if direct client path remains |
| affiliate_commissions | affiliate-commission-tracking.sql creates table and authenticated admin SELECT/INSERT/UPDATE policies; affiliate-commission-delete-policy.sql adds admin DELETE | Admin analytics UPSERT/SELECT/UPDATE/DELETE | Partial. Deletion of paid records is supported by UI and SQL; audit-retention decision required |
| admin_users | supabase-admin-setup.sql defines own-row SELECT and SECURITY DEFINER admin helper | Admin screens read current user's allowlist row | Partial. Reconcile function ACL, ownership, search_path, and all live policies |
| stores | supabase-admin-setup.sql defines public active read and admin management | Admin SELECT/INSERT in inspected admin.js | Partial. Public read is in SQL but not evidenced in inspected storefront call sites |
| seller_profiles | No base-table creation or complete RLS setup found in inspected repository SQL files | Seller registration reads/inserts; seller dashboard and membership page read/update own profile | Gap. Need canonical DDL/RLS and field-level protection for identity data |
| kini007_memberships | No complete table DDL/RLS migration found in inspected repository SQL files | Seller inserts pending membership and reads own history | Gap. Earlier database exports showed table, trigger, and policies; source-of-truth migration missing |
| kini007_membership_payments | No complete table DDL/RLS migration found in inspected repository SQL files | Seller inserts pending payment; admin reads queue and calls review RPC | Gap. Need canonical DDL/RLS/function definition and atomicity review |
| kini007_membership_prices | No complete table DDL/RLS migration found in inspected repository SQL files | Seller reads prices | Gap. Need canonical DDL, authoritative price controls, and public-read decision |
| seller_payment_methods | No complete table DDL/RLS migration found in inspected repository SQL files | No direct browser call found in inspected JavaScript files | Gap. Confirm whether active, planned, or unused before granting client access |
| video_ads | supabase-advanced-products-video-ads.sql defines scheduled public SELECT and admin management | Advanced admin writes; public video UI reads ads | Partial. Include as 12th table in access review |
| Storage seller-product-images | seller-marketplace-setup.sql defines public read and authenticated owner-folder INSERT/UPDATE/DELETE | Seller uploads under UID-prefixed object path and uses public URL | Partial. Confirm live policies and bucket configuration |
| Storage seller-product-videos | seller-product-video-setup.sql defines public read and authenticated owner-folder INSERT/UPDATE/DELETE | Seller dashboard uploads to this exact bucket under UID-prefixed path | Partial. Confirm live policies and bucket configuration |
| Storage kini007-media | supabase-advanced-products-video-ads.sql defines public read and admin upload/update/delete | Advanced admin uploads campaign media | Partial. Confirm live policies and intended public visibility |
| Storage seller-identity-documents | No bucket/policy definition found in inspected repository SQL files | Seller registration uploads identity document | Critical evidence gap. Confirm bucket is private and seller/admin object access is properly restricted |

## 3. Specific SQL design concerns

### A. Overlapping catalogue migrations
Both enterprise-category-system.sql and supabase-advanced-products-video-ads.sql create/alter product_categories, enable RLS, grant privileges, and drop/recreate policy names. They are not interchangeable with a migration ledger. Confirm exact execution order and compare all current policies before changing anything.

### B. Seller product policy evolution
seller-marketplace-setup.sql contains an insert policy requiring the seller profile to be active. Earlier database exports supplied during this project also indicated membership-related restrictive product policies. The repository script alone does not represent the full live policy composition. Preserve the live membership restriction until a full policy export proves the complete behavior.

### C. Anonymous affiliate click ingestion
The storefront posts click rows directly to /rest/v1/affiliate_clicks with the public publishable key. The inspected repository SQL only adds click_ref; it does not define the table or a narrow anonymous INSERT policy. Do not remove anonymous insertion until click ingestion is moved to a trusted backend, or the live policy is confirmed and hardened for the direct client design.

### D. Commission delete and payout history
The commission tracking migration defines admin SELECT/INSERT/UPDATE. A separate migration explicitly enables admin DELETE. The analytics UI exposes a Delete action even for paid rows after a second confirmation. This conflicts with strong financial audit-trail practice. Owner decision: replace delete with immutable correction/reversal and retain a documented exception path only if required.

### E. Identity document Storage
The application uploads identity documents to seller-identity-documents, but the inspected SQL set does not create the bucket or define policies. Treat the bucket as sensitive. Do not infer it is private merely because the app stores a path in seller_profiles. Obtain live bucket configuration and complete storage.objects policies before approving any access matrix.

### F. Membership transaction and price validation
The seller UI inserts a membership row and then inserts a payment row in separate calls. A failed second call can leave a pending membership without a payment record. The previously inspected review RPC checks admin authorization, row ownership, pending states, and locks rows, but its inspected body did not establish amount/currency validation against authoritative pricing. Address these through a single transactional submission RPC and server-side price validation before production release.

## 4. Evidence gaps blocking an executable permission migration

| Priority | Missing evidence / decision | Required owner action |
|---|---|---|
| Critical | Complete live RLS policies for all 12 tables, including permissive/restrictive flags and roles | Export full pg_policies result |
| Critical | Full effective ACLs and ownership for all 12 tables, sequences, views, functions, and schema | Export complete ACL/ownership results; include anon, authenticated, service_role, and PUBLIC |
| Critical | Storage bucket list and all Storage policies | Export bucket metadata and storage.objects policies, especially identity documents |
| High | Canonical DDL/migrations for seller profiles, affiliate clicks, and all membership/finance tables | Locate original SQL or reconstruct from verified live schema with owner sign-off |
| High | All SECURITY DEFINER functions, signatures, owners, config/search_path, and EXECUTE ACLs | Export full function inventory and definitions |
| High | Current default privileges by object owner and schema | Verify separately for postgres and supabase_admin, and identify actual migration owner |
| High | Whether seller_payment_methods is active | Confirm feature usage and whether client/API access is intended |
| High | Affiliate click ingestion architecture | Keep narrowly scoped anon INSERT or approve server-side ingestion refactor |
| High | Commission deletion policy | Approve immutable financial audit trail or document exception |
| Medium | Whether public pages need stores and kini007_membership_prices anonymous reads | Confirm intended product behavior |

## 5. Required read-only evidence collection

Run only read-only SELECT queries in Supabase SQL Editor. Do not run DDL, GRANT, REVOKE, INSERT, UPDATE, DELETE, or policy changes as part of this evidence step.

### 5.1 All RLS policies in public schema

```sql
select schemaname, tablename, policyname, permissive, roles,
       cmd, qual, with_check
from pg_policies
where schemaname = 'public'
order by tablename, cmd, policyname;
```

### 5.2 Storage bucket metadata

```sql
select id, name, public, file_size_limit, allowed_mime_types
from storage.buckets
order by id;
```

### 5.3 Storage object policies

```sql
select schemaname, tablename, policyname, permissive, roles,
       cmd, qual, with_check
from pg_policies
where schemaname = 'storage'
  and tablename = 'objects'
order by policyname;
```

### 5.4 Public-schema object inventory

```sql
select table_schema, table_name, table_type
from information_schema.tables
where table_schema = 'public'
order by table_name;
```

### 5.5 Functions with security attributes

```sql
select n.nspname as schema_name,
       p.proname as function_name,
       pg_get_function_identity_arguments(p.oid) as identity_arguments,
       pg_get_userbyid(p.proowner) as owner,
       p.prosecdef as security_definer,
       p.proconfig as function_config,
       p.proacl
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
order by p.proname, identity_arguments;
```

Save complete result exports. If the SQL Editor truncates output, export/download the full result instead of relying on a partial display.

## 6. Decision register — do not silently assume

| Decision | Safe default pending approval |
|---|---|
| Identity document bucket | Private; no anonymous object read |
| Product image/video buckets | Public read only if public product display is intended; owner-folder writes |
| Admin allowlist | Self-row read only; writes restricted to trusted owner process |
| Affiliate clicks | Minimal anonymous INSERT only while direct public-client ingestion remains |
| Commissions | Admin-only; preserve records; prefer reversal over DELETE |
| Membership and payment writes | Authenticated seller ownership plus database-side validation |
| Membership price writes | Admin/trusted owner only |
| seller_payment_methods | No client access until feature and field exposure are confirmed |
| video_ads | Public read of active scheduled ads; admin-only writes |

## 7. Subsequent Production change — removal of anomalous table

The project owner explicitly authorized permanent deletion of `public."Samsung Galaxy A55"` from Supabase Production. Before deletion, owner-supplied read-only results showed 0 rows, no foreign-key dependencies, no dependent views, no triggers, and only the table's primary-key index. The owner reported successful execution of `DROP TABLE IF EXISTS public."Samsung Galaxy A55" RESTRICT;` and then reported that the verification query against `pg_tables` returned `Success. No rows returned`. No CASCADE was used.

Accordingly, the earlier 16-table ownership export and any references in this reconciliation to `Samsung Galaxy A55` are historical snapshots and must not be treated as current inventory. The auditor did not independently execute SQL or connect to Supabase; the deletion and verification are recorded from owner-provided results. This record does not independently verify backup/restore coverage.

## 8. Change-control statement

This reconciliation is based on repository files and prior user-supplied exports. It is not a live security certification. No Production SQL was executed, no GRANT/REVOKE or RLS/Storage policy was changed, no live data was read or modified, and no deployment or merge to main was performed.

**Next gate:** collect the read-only evidence in Section 5, reconcile it against the gaps in Section 4, and obtain owner decisions in Section 6. Only then draft a reviewed, reversible migration for a non-production environment.
