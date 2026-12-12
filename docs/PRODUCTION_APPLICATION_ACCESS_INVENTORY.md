# KINI007 Application Database Access Inventory

**Status:** Read-only source-code audit — draft findings, not an authorization to change Production  
**Audited source:** GitHub `main` at commit `690e415319be3e7f05c7272f8a4b1f0fb7761646`  
**Preparation branch:** `release/production-preparation`  
**Audit method:** Static inspection of browser JavaScript and SQL setup files. No live database/API requests were made.

## 1. Executive summary

The browser application uses the Supabase publishable key and performs direct PostgREST/SDK operations from client-side JavaScript. This means the access matrix must preserve several direct authenticated workflows; a design that moves every write to `service_role` would break current functionality unless the application is first refactored.

Key findings:

- Public storefront reads active `products` and `product_categories`.
- Public storefront sends affiliate click events directly to `affiliate_clicks` using the publishable key. Therefore a direct `anon` INSERT path is currently required unless click ingestion is moved to a trusted backend/Edge Function.
- Admin UI directly performs CRUD on `products`, `product_categories`, and `stores`; it checks `admin_users` client-side before showing the UI. RLS must independently enforce admin authorization.
- Seller UI directly reads/writes `seller_profiles` and seller-owned `products`, and uploads product media to Supabase Storage.
- Membership UI directly reads `kini007_membership_prices`, inserts `kini007_memberships` and `kini007_membership_payments`, and reads seller membership history.
- Membership admin UI reads payments and calls `kini007_review_membership_payment` RPC to approve/reject.
- Affiliate analytics UI reads `affiliate_clicks`, and imports, reads, updates, and deletes `affiliate_commissions` after a client-side admin allowlist check.
- `admin-advanced.js` uses `video_ads` and the `kini007-media` Storage bucket. `video_ads` is outside the earlier 11-table permission matrix and must be added to the scope.

## 2. File-by-file access inventory

| Source file | Database / Storage objects | Operations observed | Identity / gate in client code |
|---|---|---|---|
| `app.js` | `products`, `product_categories`, `affiliate_clicks` | SELECT active products/categories; POST affiliate click | Public page; publishable key; no login |
| `admin.js` | `admin_users`, `products`, `product_categories`, `stores` | SELECT admin allowlist; SELECT/INSERT/UPDATE/DELETE products and categories; SELECT/INSERT stores | Supabase email/password session, then `admin_users.is_active` check |
| `admin-advanced.js` | `admin_users`, `products`, `product_categories`, `video_ads`, Storage `kini007-media` | SELECT admin allowlist; SELECT/UPDATE products; SELECT/INSERT/UPDATE categories; SELECT/INSERT/UPDATE video ads; upload video | Existing admin session, then client-side `admin_users.is_active` check |
| `seller.js` | `seller_profiles`, Storage `seller-identity-documents` | SELECT own profile; INSERT profile; upload identity document | Seller sign-up/login session |
| `seller-dashboard.js` | `seller_profiles`, `product_categories`, `products`, Storage `seller-product-images`, seller video bucket | SELECT own profile/categories/products; INSERT/UPDATE/DELETE own products; upload product image/video | Authenticated seller session; profile must be active in UI |
| `membership.js` | `seller_profiles`, `kini007_membership_prices`, `kini007_memberships`, `kini007_membership_payments` | SELECT/UPDATE own seller profile; SELECT prices; INSERT membership/payment; SELECT own membership history | Authenticated seller session |
| `membership-admin.js` | `admin_users`, `kini007_membership_payments`, RPC `kini007_review_membership_payment` | SELECT admin allowlist; SELECT payment queue; RPC approval/rejection | Authenticated session and client-side active-admin check |
| `kini007-affiliate-analytics.js` | `admin_users`, `affiliate_clicks`, `affiliate_commissions` | SELECT admin allowlist/clicks/commissions; UPSERT commissions; UPDATE status; DELETE commission | Client-side active-admin check before operations |

## 3. Per-object access requirements evidenced in code

### `products`
- Public SELECT of active products is required by `app.js`.
- Admin client performs SELECT, INSERT, UPDATE, DELETE.
- Seller dashboard performs SELECT, INSERT, UPDATE, DELETE scoped by `seller_id = auth.uid()` in its queries.
- Advanced admin editor updates metadata fields.
- RLS must enforce seller ownership, active seller/membership rules, and admin-only management independently of UI checks.

### `product_categories`
- Public SELECT of active categories is required by storefront and seller category selectors.
- Admin clients read, insert, update, and delete categories.
- Seller dashboard only reads active categories.
- Admin-only write policy is required; public/seller clients need read only.

### `affiliate_clicks`
- Storefront posts click rows directly through `/rest/v1/affiliate_clicks` with the publishable key and no user session requirement.
- Admin analytics reads click rows after checking `admin_users`.
- Therefore current code implies a narrow anonymous INSERT path and authenticated admin-only SELECT path, not blanket anonymous table access.
- Consider moving click ingestion behind a server-side endpoint with validation/rate limiting. Until then, any anon INSERT policy should validate/limit accepted fields and should not permit anonymous SELECT, UPDATE, or DELETE.

### `admin_users`
- Admin pages SELECT only the current user's `user_id,is_active` row to determine whether to display admin functionality.
- No browser code in this inventory performs INSERT, UPDATE, or DELETE on this table.
- Allowlist writes should remain a trusted owner/admin process. RLS must prevent users from reading other admins' rows.

### `stores`
- Admin UI SELECTs and INSERTs stores. The inspected `admin.js` path does not show store UPDATE/DELETE controls.
- Public store reads are part of the proposed matrix but were not confirmed in the inspected storefront `app.js` access calls. Confirm whether any public page reads stores before retaining anon SELECT.

### `seller_profiles`
- Seller registration SELECTs own profile fields including identity type, identity number, and identity document path; INSERTs the seller profile.
- Seller dashboard reads a reduced set of own fields.
- Membership UI reads/updates own country and income-category fields.
- Never expose identity fields through anonymous/public reads. Because RLS is row-level, use column grants, a restricted view, or a separate private-data design if different own-profile screens must see different columns.
- Storage bucket `seller-identity-documents` must be separately reviewed for private access and object-path ownership.

### `kini007_membership_prices`
- Membership UI SELECTs price rows filtered by pricing category and plan.
- No browser-side price INSERT/UPDATE/DELETE was found.
- Authenticated seller SELECT is required. Public anonymous SELECT is not evidenced by this UI; decide separately if public pricing display is intended.

### `kini007_memberships`
- Seller UI INSERTs a pending membership row and SELECTs own history.
- Membership insert validation trigger/function is part of the database-side control path.
- Seller must not be able to directly set approval, activation, reviewer, or validity fields. Validate ownership, allowed plan/duration, and authoritative price server-side/database-side.

### `kini007_membership_payments`
- Seller UI INSERTs a pending payment row and reads own history indirectly through membership rows.
- Admin UI SELECTs payment queue and joined membership details.
- Admin review is performed through `kini007_review_membership_payment` RPC, not direct browser UPDATE.
- The current UI creates the membership and payment in two separate client requests. If the second request fails, an orphan pending membership may remain. Consider a single transactional RPC for both inserts.
- Payment approval must verify the authoritative amount/currency and payment evidence; the UI confirmation alone is not validation.

### `affiliate_commissions`
- Analytics UI UPSERTs imported rows, SELECTs records, UPDATEs status, and DELETEs records.
- These operations are guarded by a client-side admin check, but must also be enforced by RLS/function authorization.
- The UI permits deletion of paid records after a second confirmation. This is an auditability risk; prefer immutable records and a reversal/correction workflow rather than deleting payout history.

### `video_ads` — scope expansion required
- Advanced admin UI SELECTs all video ads, INSERTs ads, and UPDATEs active status.
- The table was not included in the previous 11-table permission matrix.
- Add it to the next permission review: public SELECT only for active ads within schedule; authenticated writes restricted to active admins. No public write access.

## 4. Storage access surfaces requiring separate review

| Bucket | Observed client use | Required security review |
|---|---|---|
| `seller-identity-documents` | Seller uploads identity document; own profile stores object path | Private bucket; seller can access only own object path; admin review access controlled and logged |
| `seller-product-images` | Seller uploads images under a folder named with their auth UID; public URL is used | Confirm public read is intentional; restrict INSERT/UPDATE/DELETE to matching UID folder |
| Seller video bucket | Seller dashboard uploads product video and obtains public URL | Confirm exact bucket name and matching UID folder policies |
| `kini007-media` | Admin uploads campaign videos; public URL used | Public read only if published media is intended; upload/update/delete admin-only |

Storage policies are not covered by table GRANTs or the 11-table matrix. Review bucket visibility, MIME/size limits, path ownership, update/delete, and admin access independently.

## 5. Corrections required to the proposed role matrix

1. `affiliate_clicks`: change the proposed `anon —` entry to **conditional INSERT only** for the current client implementation, or explicitly refactor click tracking to a trusted server endpoint before removing anon INSERT.
2. `video_ads`: add a 12th table to the database access review.
3. `kini007_membership_prices`: authenticated SELECT is evidenced; anonymous SELECT is not evidenced by the inspected client code.
4. `stores`: admin SELECT/INSERT is evidenced; public SELECT is not evidenced by the inspected storefront code.
5. `affiliate_commissions`: admin-only direct browser operations include UPSERT, SELECT, UPDATE, and DELETE. Consider removing DELETE from the UI and policy after a replacement correction/reversal workflow exists.
6. `seller_profiles`: own-profile SELECT/INSERT/UPDATE is required; sensitive identity columns need separate column-level protection or a safe view.
7. Seller product and membership operations depend on authenticated direct client access. Do not revoke these privileges until equivalent secured RPC/backend workflows are implemented and tested.

## 6. Security observations and limitations

- Client-side `admin_users` checks are UI gates, not security boundaries. RLS and SECURITY DEFINER RPC authorization must enforce the same rules server-side.
- The publishable key is present in browser configuration. This is expected for Supabase browser clients; it must not be confused with a secret/service-role key. Security depends on RLS, grants, and secure RPC/storage policies.
- The inventory shows no service-role key or server-side service-role call in the inspected browser files. This does not prove there is no separate backend or Edge Function.
- Static source inspection does not prove that the deployed GitHub Pages site is identical to the current `main` branch.
- SQL migration files, database exports, Storage policies, Edge Functions, and live effective privileges must be reconciled before executable permission changes are approved.

## 7. Next required work

1. Inspect all SQL definitions/policies for the 12 tables and all four Storage buckets.
2. Inspect seller video bucket exact name and identity-document bucket policy.
3. Compare the live ACL/RLS exports against the code call sites listed above.
4. Decide whether to keep anonymous click insertion or move it to a server-side endpoint.
5. Resolve whether stores and membership prices need public anonymous reads.
6. Replace two-request membership/payment submission with a single transactional function if approved.
7. Decide whether commission records may ever be deleted; preserve paid payout history by default.
8. Update the role matrix and migration draft only after these decisions are documented.

## 8. Change-control statement

This is a static code inventory only. No Supabase query, SQL migration, GRANT/REVOKE, Storage policy change, deployment, merge to `main`, or live data modification was performed.
