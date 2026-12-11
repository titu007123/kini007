# KINI007 SQL Migration Inventory and Dependency Order

Repository: `titu007123/kini007`
Inventory source: Git tree for `main`, commit `690e415319be3e7f05c7272f8a4b1f0fb7761646`.
Inventory scope: every tracked file ending in `.sql` at that commit. This is a repository inventory, not proof of which SQL has been applied to Supabase.

## Complete SQL file inventory (9 files)

| # | File | Purpose / objects touched | Dependency / caution |
|---|---|---|---|
| 1 | `supabase-admin-setup.sql` | Creates `admin_users`, `is_kini007_admin()`, admin RLS policies for `products`, creates `stores`. | Assumes the existing `products` table and Supabase Auth. Admin UUID insertion is a separate commented manual step. |
| 2 | `supabase-advanced-products-video-ads.sql` | Adds product catalog fields/indexes; creates `product_categories`, `video_ads`, media bucket and policies; seeds starter categories. | Explicitly requires #1 first because it calls `is_kini007_admin()`. Assumes `products` and Supabase Storage exist. |
| 3 | `enterprise-category-system.sql` | Expands/normalizes `product_categories`, seeds root/child categories, adds category FK/index and category RLS. | Depends on `products` and `is_kini007_admin()`. If run after #2, it normalizes the starter category slugs. |
| 4 | `catalog-category-mapping.sql` | Maps legacy product category fields to `category_id`; creates sync function and trigger. | Explicitly says run after #3; requires `products.subcategory` and category hierarchy. |
| 5 | `affiliate-commission-tracking.sql` | Creates `affiliate_commissions`, indexes, RLS policies, updated-at trigger. | Requires `products` and `is_kini007_admin()`; product FK uses `products(id)`. |
| 6 | `affiliate-commission-delete-policy.sql` | Grants DELETE and adds admin-only delete policy on `affiliate_commissions`. | Must follow #5 and requires `is_kini007_admin()`. |
| 7 | `involve-asia-click-subid.sql` | Adds `click_ref` and partial index on `affiliate_clicks`. | Requires existing `affiliate_clicks` table. No file in this inventory creates that table. |
| 8 | `seller-marketplace-setup.sql` | Adds `products.seller_id`, seller product RLS policies, product image bucket/policies. | Requires existing `seller_profiles(user_id, is_active)`; no file in this inventory creates `seller_profiles`. Also assumes `products` and Storage. |
| 9 | `seller-product-video-setup.sql` | Adds `products.video_url`, seller video bucket and policies. | Requires `products` and Supabase Storage. Seller-specific folder policies assume authenticated users. |

## Recommended dependency order (conditional, not execution authorization)

The order below is a dependency-based proposal from the SQL contents. It is not an assertion that these migrations are all needed, safe, or unapplied.

### Core admin and catalog
1. `supabase-admin-setup.sql`
2. `supabase-advanced-products-video-ads.sql`
3. `enterprise-category-system.sql`
4. `catalog-category-mapping.sql`

Reasoning: #1 defines `is_kini007_admin()`; #2 explicitly requires it. #3 can then normalize/expand the starter categories. #4 explicitly depends on #3.

Important overlap: #2 and #3 both create/manage `product_categories` and related RLS policies. They are not independent migrations to run blindly. Review their combined effects against the live schema and existing category rows before execution.

### Affiliate tracking
5. `affiliate-commission-tracking.sql`
6. `affiliate-commission-delete-policy.sql`
7. `involve-asia-click-subid.sql` only after confirming `affiliate_clicks` exists.

Items #5 and #6 form a clear sequence. #7 is a separate change to the existing click-tracking table and cannot be considered ready until that table's schema is confirmed.

### Seller uploads
8. `seller-marketplace-setup.sql` only after confirming the complete `seller_profiles` table and its columns/policies.
9. `seller-product-video-setup.sql` after confirming `products` and Storage. If seller folder authorization is intended, validate the seller identity and ownership model first.

The seller scripts are not fully dependency-closed in this repository: `seller_profiles` creation is absent from the nine SQL files.

## Missing prerequisites / unresolved items
- `KINI007_Migration_Preflight.sql` was not present at the repository root on the inspected `main` tree; it is not included in this 9-file inventory.
- No SQL file in this inventory creates the base `products` table.
- No SQL file creates `affiliate_clicks`.
- No SQL file creates `seller_profiles`.
- No authoritative migration ledger or Supabase migration-history record has been reconciled with these files.
- The live database schema, RLS policies, Storage buckets/policies, and existing category data have not been inspected through Supabase in this task.

## Release restrictions
- This document records source-code inspection only.
- No SQL was executed against Supabase.
- Do not run this sequence on Production until the live schema and migration history are reconciled, backup/restore evidence is confirmed, overlapping policies are reviewed, and the owner explicitly approves execution.
- Do not infer that a file is unapplied merely because the Supabase dashboard previously displayed no migrations; verify the actual database state first.
