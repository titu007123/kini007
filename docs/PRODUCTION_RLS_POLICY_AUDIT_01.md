# KINI007 RLS Policy Audit — Supabase Export 01

**Status:** Read-only review of owner-supplied CSV export  
**Source file:** Supabase Snippet Untitled query(1).csv  
**Schema filter:** public  
**Review scope:** The 42 exported policy rows across 13 tables  
**Change control:** No SQL was executed. No Production policy, grant, data, deployment, or main-branch change was made.

## 1. Executive summary

The CSV contains 42 RLS policies across 13 public tables. It includes both permissive and restrictive policies. This is evidence for the policy layer, not a complete effective-access audit: table privileges, ownership, FORCE ROW LEVEL SECURITY, views, functions, Storage policies, and API behavior are separate controls.

Key findings:
1. affiliate_clicks has an explicit anon,authenticated INSERT policy named Allow public affiliate click tracking. Its WITH CHECK validates only maximum lengths for product_name, platform, and destination_url. It does not, in this policy expression, validate destination host allowlists, click authenticity, rate limits, or the other inserted columns.
2. affiliate_clicks SELECT is restricted to authenticated users whose row exists in admin_users with is_active = true.
3. products has public anonymous SELECT only when is_active = true. No separate authenticated customer-wide active-products SELECT policy appears in this export. Authenticated sellers can view their own rows; admins can view all rows.
4. products has two RESTRICTIVE policies for seller INSERT and UPDATE that enforce active membership for sellers attempting to publish/maintain active products. These policies must not be accidentally removed.
5. seller_profiles and seller_payment_methods have own-row seller policies and admin read policies. RLS is row-level; it does not hide sensitive columns within a seller's own row.
6. Membership prices and country categories are readable by all authenticated users under the exported policies. No anonymous read policy is shown.
7. affiliate_commissions allows authenticated admin SELECT, INSERT, UPDATE, and DELETE. The DELETE policy confirms the current database policy layer supports permanent admin deletion.
8. video_ads and stores expose scheduled/active public reads and admin management policies.
9. admin_users has only an authenticated own-row SELECT policy in this export.

## 2. Policy inventory

| Table | Policy rows | Commands in export | Main access pattern |
|---|---:|---|---|
| admin_users | 1 | SELECT | Authenticated user reads own allowlist row |
| affiliate_clicks | 2 | INSERT, SELECT | Public click insertion; admin-only read |
| affiliate_commissions | 4 | SELECT, INSERT, UPDATE, DELETE | Authenticated admin-only operations |
| kini007_country_categories | 1 | SELECT | All authenticated users |
| kini007_membership_payments | 3 | SELECT, INSERT, UPDATE | Seller own pending payment; admin review |
| kini007_membership_prices | 1 | SELECT | All authenticated users |
| kini007_memberships | 3 | SELECT, INSERT, UPDATE | Seller own pending membership; admin review |
| product_categories | 3 | SELECT, ALL | Public active read; admin management |
| products | 11 | SELECT, INSERT, UPDATE, DELETE | Public active read; seller-owned access; admin access; membership restrictions |
| seller_payment_methods | 5 | SELECT, INSERT, UPDATE, DELETE | Seller own methods; active admin read |
| seller_profiles | 4 | SELECT, INSERT, UPDATE | Seller own profile; active admin read |
| stores | 2 | SELECT, ALL | Public active read; admin management |
| video_ads | 2 | SELECT, ALL | Public active scheduled read; admin management |

## 3. Findings requiring attention

### 3.1 Affiliate click INSERT is present, but validation is narrow

Exported policy: Allow public affiliate click tracking; roles anon,authenticated; command INSERT. WITH CHECK applies maximum lengths to product_name (500), platform (100), and destination_url (2000).

This confirms anonymous INSERT is deliberately enabled in the current RLS policy set; it is not merely inferred from frontend code. However, the policy expression does not show URL scheme/host validation, platform allowlisting, click-rate controls, or checks for all other columns. RLS policy text alone also does not establish the table's column grants or constraints.

Recommendation: keep the current path intact until a replacement is implemented, but assess a server-side click endpoint or stricter database validation. Do not revoke anon INSERT in this preparation stage.

### 3.2 Product catalogue: anonymous and authenticated customer behavior differ

Anonymous users have Public can view active products with is_active = true. Authenticated sellers have Sellers can view own products. Authenticated admins have Kini007 admins can view all products.

No authenticated customer-wide active product SELECT policy appears in the supplied export. If logged-in customers should browse the same active catalogue as logged-out visitors, this may be a functional gap. Confirm intended behavior before adding a policy.

### 3.3 Seller membership restriction policies are RESTRICTIVE

Two policies are marked RESTRICTIVE: kini007_membership_required_for_seller_insert and kini007_membership_required_for_seller_update. They require that a seller's active product insert/update is supported by an active, unexpired membership, while allowing cases where the row is not the caller's own seller row or the product is inactive. Because restrictive policies combine with permissive policies using AND semantics, preserve and evaluate them together with all other product policies. Do not replace them with a permissive policy or drop them as cleanup.

### 3.4 Seller identity and payment data need column-level review

seller_profiles permits sellers to read their own profile row; seller_payment_methods permits sellers to read their own payment-method rows. These row-level policies do not conceal identity numbers, document paths, bank/payment account identifiers, or other sensitive fields within those rows. Consider column privileges or narrowly scoped views/RPCs if the UI does not need every field.

### 3.5 Commission DELETE is enabled for admins

KINI007 admins can delete affiliate commissions permits authenticated admins for whom is_kini007_admin() returns true to delete commission rows. This matches the previously inspected UI behavior. It is a financial auditability risk, particularly for paid records. Prefer a reversal/correction workflow with immutable history; do not change the current policy until replacement behavior and records retention are approved.

### 3.6 Membership payment UPDATE is admin-only in the policy export

kini007_payments_update_admin_only permits updates only when is_kini007_admin() is true. Seller payment insertion is restricted to own seller ID, pending status, and a matching own pending membership. Seller payment SELECT is own-row or admin. Confirm that the review RPC is the only intended admin update path and that its authorization/amount validation is correct.

### 3.7 Membership pricing and country categories are authenticated-only

The export shows kini007_membership_prices_read_auth and kini007_country_categories_read_auth with USING (true) for authenticated. It does not show anonymous read policies. This is consistent with the inspected membership page requiring a seller login, but if public pricing or country selection is required before login, it needs an explicit product decision.

## 4. Important limitations

This CSV is a pg_policies-style policy export. It does not prove table privileges granted to anon/authenticated/service_role/PUBLIC; whether RLS is enabled or forced; whether owners or BYPASSRLS roles bypass policies; whether column-level grants expose fields; whether SECURITY DEFINER functions bypass or correctly enforce access; whether Storage buckets and storage.objects policies are safe; whether views/RPCs/triggers expose data; or whether the export contains every policy in the database.

## 5. Follow-up evidence still required

1. Table ownership, RLS enabled/forced status, and complete table/column ACLs for the same tables.
2. Storage bucket metadata and all storage.objects policies, especially seller-identity-documents.
3. Complete function inventory, definitions, SECURITY DEFINER attributes, owners, search paths, and EXECUTE ACLs.
4. Confirm whether logged-in customers are intended to browse active products.
5. Confirm whether public visitors should see membership prices/country categories.
6. Confirm retention policy for paid commissions and whether permanent deletion must be removed from the admin UI.
7. Reconcile all 13 tables here with the broader 12-table security review and any additional tables found in the live schema.

## 6. Next read-only query

To check whether RLS is enabled/forced for all public tables:

```sql
select n.nspname as schema_name,
       c.relname as table_name,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as force_rls
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relkind in ('r','p')
order by c.relname;
```

Export the full result as CSV. This is a read-only SELECT query.

## 7. Change-control statement

This document records findings from the uploaded CSV only, combined with already documented repository call-site context where explicitly noted. No policy, grant, table, function, Storage configuration, live data, deployment, or main branch was modified. This is not authorization to execute remediation SQL.

## 8. Current post-deletion RLS policy recheck — owner-supplied export

**Source:** `Supabase Snippet Untitled query (7)(1).csv`  
**Rows returned:** 42 policies across 13 public tables.  
**Comparison:** The export has the same policy count and table coverage as the previously reviewed 42-policy export. The anomalous `Samsung Galaxy A55` table is absent.

### Current policy distribution

| Table | Policies |
|---|---:|
| admin_users | 1 |
| affiliate_clicks | 2 |
| affiliate_commissions | 4 |
| kini007_country_categories | 1 |
| kini007_membership_payments | 3 |
| kini007_membership_prices | 1 |
| kini007_memberships | 3 |
| product_categories | 3 |
| products | 11 |
| seller_payment_methods | 5 |
| seller_profiles | 4 |
| stores | 2 |
| video_ads | 2 |
| **Total** | **42** |

The policy expressions and roles in this current export match the previously documented patterns in Sections 1–3. In particular:
- The two product membership policies remain marked RESTRICTIVE: `kini007_membership_required_for_seller_insert` and `kini007_membership_required_for_seller_update`.
- Anonymous affiliate click INSERT remains enabled for `anon,authenticated`, with length checks for selected text fields.
- Admin-only affiliate commission DELETE remains present.
- Public active-product, active-category, active-store, and scheduled-active-video-ad read policies remain present.
- The two backup tables in the 15-table inventory do not appear in this policy export. This means no policy rows were returned for them by this query; it does not by itself prove RLS is disabled or that the tables are inaccessible. Their RLS status and table grants must be evaluated together.

### Current interpretation

The current policy export is consistent with the prior 42-policy export and does not show an unexpected policy-count change after deletion of `Samsung Galaxy A55`. The policy export covers 13 of the 15 current public tables; the two backup tables require separate review. No policy changes are recommended solely from this comparison.

This remains a policy-layer review, not an effective-access certification. Table/column privileges, RLS flags, ownership, role attributes, functions, views, and Storage policies remain separate audit workstreams. The auditor reviewed the owner-supplied CSV and did not independently connect to Supabase.
