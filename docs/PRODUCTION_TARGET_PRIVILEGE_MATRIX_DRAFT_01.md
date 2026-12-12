# KINI007 Production Target Privilege Matrix — Draft for Review

**Status:** Preparation draft; not an approved migration.  
**Branch:** `release/production-preparation`  
**Evidence basis:** Owner-supplied Production CSV exports, static frontend/SQL source review, and existing RLS/table privilege audit documents. No direct Production database connection was used.

## 1. Executive decision

The supplied effective table-privilege export reports SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, and TRIGGER as effective for `anon`, `authenticated`, and `service_role` on all 15 public tables. The raw table ACL export also reports the same eight privileges for those grantees. This is materially broader than the browser workflows identified in the source audit.

The latest column privilege export contains 100 rows:
- `admin_users`: three columns (`user_id`, `is_active`, `created_at`) each show INSERT, REFERENCES, SELECT, and UPDATE for `anon`, `authenticated`, and `service_role`.
- `affiliate_clicks`: six columns show INSERT, REFERENCES, SELECT, and UPDATE for the three roles, with the supplied export containing five columns for authenticated/service_role and six for anon (confirm the exact rows against the source CSV before migration generation).
- No column-level DELETE grant appears in this export. Table-level DELETE is nevertheless reported in the effective table privilege export.

Column grants are additive to table grants; an absence of a column grant does not remove access already inherited from a table-level grant. RLS does not neutralize TRUNCATE, TRIGGER, or REFERENCES privileges. Do not run blanket REVOKEs.

## 2. Draft target matrix

Legend:
- **Allow** = operation is evidenced or a clear product requirement, subject to RLS and server-side authorization.
- **Conditional** = retain only after confirming the relevant feature and access path.
- **Deny** = target should not expose this operation to that client role.
- This matrix describes intended client-role access, not owner access or an exhaustive service backend grant list.

| Table | anon | authenticated | service_role |
|---|---|---|---|
| `products` | SELECT active/public catalogue only | SELECT; seller INSERT/UPDATE/DELETE own eligible products; admin management | Conditional server-side operations only |
| `product_categories` | SELECT active categories if public catalogue requires it | SELECT; admin INSERT/UPDATE/DELETE | Conditional server-side operations only |
| `affiliate_clicks` | INSERT only for click ingestion; no read/update/delete | SELECT for authorized admin analytics; no routine client write unless separately required | Server-side ingestion/analytics only if used |
| `affiliate_commissions` | No access | Admin SELECT/INSERT/UPDATE only if current import workflow remains; avoid DELETE and use reversal/correction | Server-side import/payout processing only if implemented |
| `admin_users` | No access | SELECT only the current user's minimal admin-status row, enforced by RLS; no client INSERT/UPDATE/DELETE | Trusted server/owner workflow only |
| `stores` | Conditional SELECT active stores only if public store browsing is confirmed | Admin SELECT/INSERT; UPDATE/DELETE only if implemented and required | Conditional server-side operations only |
| `seller_profiles` | No access | Seller SELECT/INSERT/UPDATE own profile; admin SELECT as required; minimize identity columns | Trusted server-side access only |
| `seller_payment_methods` | No access | No direct browser access found in inspected JS; deny until a documented UI/API caller is confirmed | Trusted backend/admin access only if feature requires it |
| `kini007_memberships` | No access | Seller INSERT pending membership and SELECT own history; pending-only UPDATE only if the current policy/workflow requires it; admin review via protected path | Server-side operations only if implemented |
| `kini007_membership_payments` | No access | Seller INSERT pending payment and SELECT own records; no direct approval UPDATE; admin queue read and approval via authorized RPC | Trusted payment/reconciliation only if implemented |
| `kini007_membership_prices` | Conditional SELECT only if public pricing display is intended | SELECT plan/price data; no client writes | Trusted price maintenance only |
| `kini007_country_categories` | Conditional SELECT if public pages need it | SELECT lookup data; no client writes | Trusted maintenance only |
| `kini007_flat_migration_backup_categories` | No access | No access | No routine API access; owner-controlled archival access |
| `kini007_flat_migration_backup_products` | No access | No access | No routine API access; owner-controlled archival access |
| `video_ads` | SELECT active and in-schedule ads only | Admin SELECT/INSERT/UPDATE; DELETE only if a documented admin workflow requires it | Conditional server-side operations only |
| `affiliate_clicks` and all other tables | Client grants must not include TRUNCATE, TRIGGER, REFERENCES, or MAINTAIN | Client grants must not include TRUNCATE, TRIGGER, REFERENCES, or MAINTAIN | Do not assume service_role needs every privilege; scope to actual server functions |

## 3. Column-level exposure requiring priority review

### `admin_users`
The export reports four column privileges (INSERT, REFERENCES, SELECT, UPDATE) on all three columns for all three API roles. This is inconsistent with the observed browser workflow, which only reads the current user's `user_id,is_active` to decide whether to display admin UI. Admin allowlist writes should be owner-controlled or performed through a trusted administrative process. Anonymous access should be denied. Authenticated SELECT must be constrained to the current user's row and ideally expose only the minimum fields required.

### `affiliate_clicks`
The storefront directly inserts click events anonymously, so a narrowly constrained anon INSERT path is currently evidenced. Anonymous SELECT and UPDATE are not evidenced by the inspected UI and should be denied. Authenticated SELECT is needed for the admin analytics UI, subject to admin authorization. Validate accepted fields and consider server-side ingestion/rate limiting. The exact column-level row set should be reconciled with the uploaded CSV before migration SQL is written.

### Identity and financial fields
The column inventory identifies identity data in `seller_profiles`, bank/payment details in `seller_payment_methods`, and commission/payment details in membership/commission tables. RLS controls rows, not individual columns. Consider restricted views, column grants, or server-side functions where screens require only a subset of fields. Never expose identity/payment columns through anonymous access.

## 4. Important caveats before exact GRANT/REVOKE SQL

1. The current table privilege exports show broad effective privileges on all 15 tables. Column-level grants are not the only source of access.
2. The source audit identifies direct browser operations that must continue working unless the application is refactored.
3. RLS policy behavior must be evaluated together with table grants. A grant does not bypass RLS for ordinary roles, but it can still expose dangerous table-level capabilities such as TRUNCATE or TRIGGER.
4. The `service_role` has BYPASSRLS. Keep its secret key server-side; do not grant it broad access merely because it is privileged.
5. The two flat-migration backup tables should not be exposed to browser/API roles.
6. `seller_payment_methods` has no direct browser call site in the inspected JavaScript. Confirm whether any Edge Function/backend uses it before granting API access.
7. Public reads of `stores`, `kini007_membership_prices`, and `kini007_country_categories` are conditional on actual public-page requirements.
8. `affiliate_commissions` deletion of paid records is an audit-trail risk; prefer immutable payout records and reversal entries.
9. Sequence ACLs, function EXECUTE ACLs, default ACLs, exact ownership/inherited grants, Storage policies, and complete backend/Edge Function call sites remain separate evidence gates.

## 5. Required next evidence

Before producing executable remediation SQL, collect and reconcile:
- Column privilege CSV and sensitive-column inventory CSV (both now supplied).
- Sequence privilege CSV.
- Routine/function EXECUTE privilege CSV.
- Function metadata/owner/SECURITY DEFINER/configuration/ACL CSV.
- Default ACL CSV.
- Complete current table ACLs including grantor, PUBLIC/inherited role paths, and ownership.
- Storage bucket/object policies, especially seller identity documents.
- Edge Function/server-side call sites and dependencies.
- Confirmed staging/non-production test plan and explicit owner approval.

## 6. Decision

**Draft target matrix prepared; no Production changes authorized or executed.** This document is a review artifact only. Do not copy its target descriptions into Production as blanket grants or revokes. Exact migration statements must be generated per object and signature only after all evidence and dependencies are reconciled.
