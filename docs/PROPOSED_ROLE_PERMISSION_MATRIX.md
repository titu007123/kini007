# KINI007 Proposed Role Permission Matrix

**Status:** Draft for owner review — not approved and not executed  
**Branch:** `release/production-preparation`  
**Scope:** 11 tables included in the December 2026 read-only ACL/RLS review.

## 1. Purpose and interpretation

This matrix defines a least-privilege target for review before any SQL migration is written. It is not a statement of the current effective permissions and is not authorization to change Production.

Legend:
- **R** = SELECT/read
- **C** = INSERT/create
- **U** = UPDATE
- **D** = DELETE
- **—** = no direct table privilege intended
- **Conditional** = grant only after confirming a concrete application/server call site.
- Every granted privilege remains subject to RLS where RLS is enabled. Table grants do not themselves grant row access.

Role meanings:
- `anon`: unauthenticated public website visitor.
- `authenticated`: signed-in customer, seller, or admin. RLS must separate these identities.
- `service_role`: trusted server-side Supabase role only. Never expose its key in browser/client code.

## 2. Proposed target matrix

| Table | anon | authenticated | service_role | RLS / design condition |
|---|---|---|---|---|
| `products` | R | R/C/U/D | Conditional C/U/D | Public reads only active/published rows. Authenticated seller CRUD restricted to own rows and active membership; admin management. Confirm whether customer and seller SELECT policy composition exposes only intended rows. |
| `product_categories` | R | R/C/U/D | Conditional C/U/D | Public reads active categories; authenticated writes admin-only. |
| `affiliate_clicks` | — | — | Conditional C/R | Treat click ingestion as server-side if the backend actually writes it. Do not expose click records to public or ordinary users. Confirm actual ingestion/reporting path before granting. |
| `affiliate_commissions` | — | Conditional R/C/U | Conditional R/C/U | Authenticated access admin-only through RLS; no ordinary seller/customer access unless a verified seller commission statement feature requires narrowly scoped R. Prefer status reversal over deletion for auditability. |
| `admin_users` | — | R | Conditional | Authenticated read limited to the caller's own allowlist row; admin writes should be controlled through a trusted owner/admin workflow, not broad client CRUD. Confirm no frontend path needs insert/update/delete. |
| `stores` | R | R/C/U/D | Conditional C/U/D | Public reads active stores. Authenticated writes admin-only through RLS. |
| `seller_profiles` | — | R/C/U | Conditional C/U/D | Seller reads/updates own permitted profile fields; admin can manage. Sensitive identity/bank fields must not be publicly readable. Confirm field-level exposure strategy; RLS is row-level, not column-level. |
| `kini007_memberships` | — | R/C/U (restricted) | Conditional R/C/U | Seller may read own memberships and submit only validated requests; approval/activation changes admin function only. Do not allow seller to set approval, status, or validity fields directly. Prefer function-mediated transitions. |
| `kini007_membership_payments` | — | R/C (restricted) | Conditional R/C/U | Seller reads own payment records and submits pending payment only; admin review updates status/reviewer fields. No client DELETE. Amount/currency must be validated against authoritative pricing before approval. |
| `kini007_membership_prices` | R | R | Conditional C/U/D | Public read only if pricing is intended to be public; changes admin-only. If price data should be private, remove anon R after confirming UI behavior. |
| `seller_payment_methods` | — | R/C/U (own rows only) | Conditional R/C/U/D | Seller sees/manages only own payment methods; admin access only if required for settlement operations. No anonymous access. Protect bank/account identifiers and avoid exposing them in public API responses. |

## 3. Important qualifications

1. The `authenticated` column combines customer, seller, and admin identities. It does not mean every authenticated user receives all listed operations. RLS policies must enforce role-specific row access; for sensitive state transitions, use narrowly authorized database functions.
2. `service_role` is shown as conditional because the available evidence does not establish which server-side jobs currently use each table. Its elevated bypass-RLS behavior makes indiscriminate grants and client exposure unacceptable.
3. Do not grant `TRUNCATE`, `REFERENCES`, `TRIGGER`, or `MAINTAIN` to `anon` or ordinary `authenticated` clients. These are not normal storefront CRUD requirements. Any exceptional need must be documented and separately approved.
4. Sequence privileges are separate from table privileges. Grant sequence USAGE/SELECT only where client-side inserts actually require identity values; do not apply a schema-wide blanket grant without reviewing sequences and call sites.
5. The matrix does not cover Storage buckets, views, RPC functions, sequences, or other tables outside the 11-table scope. They require separate ACL/policy review.
6. The repository SQL files show intended access patterns for some objects, but the live ACL exports showed broader grants. The live database state must be reconciled against migrations and actual frontend/backend usage before executable SQL is drafted.

## 4. Required confirmations before approval

| Decision | Proposed default | Owner confirmation required |
|---|---|---|
| Public catalogue | Anonymous visitors can read active products/categories | Yes |
| Signed-in customer catalogue | Same active catalogue as anon | Yes |
| Public stores | Anonymous visitors can read active stores | Yes |
| Membership prices | Public read allowed | Yes |
| Seller payment methods | Only owning seller and authorized settlement admins | Yes |
| Affiliate clicks | Server-side ingestion; no public read | Yes |
| Affiliate commissions | Admin-only by default; seller statements require scoped view | Yes |
| Admin allowlist writes | Trusted admin/owner process only | Yes |

## 5. Implementation gates

Do not generate or execute blanket GRANT/REVOKE statements from this draft. Before preparing a migration:
1. Inspect every RLS policy and table ACL for all 11 tables, including ownership and grants.
2. Search frontend and backend code for direct table access and RPC calls.
3. Confirm whether the app uses the Supabase client directly for seller/customer workflows.
4. Confirm the exact server-side service-role workflows.
5. Resolve the customer catalogue and public pricing decisions.
6. Record current ACLs/default ACLs for rollback.
7. Obtain owner approval and confirm backup/restore readiness.

## 6. Current decision

**Draft matrix only. No Production SQL has been generated or executed from this matrix.** No grants have been changed, no data has been modified, and no deployment or merge to `main` has occurred.
