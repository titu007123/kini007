# KINI007 SQL Migration Inventory and Dependency Order

**Repository:** `titu007123/kini007`  
**Source branch inspected:** `main`  
**Source commit:** `690e415319be3e7f05c7272f8a4b1f0fb7761646`  
**Preparation branch:** `release/production-preparation`  
**Scope:** repository SQL files visible in the recursive Git tree. No SQL was executed.

## 1. Complete visible SQL file inventory

The recursive Git tree at the source commit contains **9 files ending in `.sql`**:

| # | File | Main purpose | Key prerequisites / dependencies |
|---|---|---|---|
| 1 | `supabase-admin-setup.sql` | Creates admin allowlist, `is_kini007_admin()`, admin product policies, and `stores` | Existing `auth.users` and `public.products`; admin UUID insert is a separate manual step |
| 2 | `supabase-advanced-products-video-ads.sql` | Adds product catalog fields, categories, `video_ads`, RLS and `kini007-media` bucket/policies | Run after admin setup; requires existing `public.products` and `public.is_kini007_admin()` |
| 3 | `enterprise-category-system.sql` | Expands/normalizes category hierarchy and seeds root/child categories | Existing `public.products`; requires `public.is_kini007_admin()`; overlaps category objects introduced by file #2 |
| 4 | `catalog-category-mapping.sql` | Adds/maps `products.category_id`; creates category synchronization function/trigger | Explicitly says run after `enterprise-category-system.sql`; requires `products.subcategory` and populated `product_categories` |
| 5 | `affiliate-commission-tracking.sql` | Creates `affiliate_commissions`, indexes, RLS, admin policies and update trigger | Existing `public.products` and `public.is_kini007_admin()` |
| 6 | `affiliate-commission-delete-policy.sql` | Grants delete and adds admin-only delete policy on commissions | Must follow file #5; requires `affiliate_commissions` and `is_kini007_admin()` |
| 7 | `involve-asia-click-subid.sql` | Adds `click_ref` and index to `affiliate_clicks` | Existing `public.affiliate_clicks` table; its creation is not present among the visible SQL files |
| 8 | `seller-marketplace-setup.sql` | Adds seller ownership to products, seller RLS and seller image bucket/policies | Requires `public.seller_profiles(user_id, is_active)`; seller profile table creation is not present among the visible SQL files |
| 9 | `seller-product-video-setup.sql` | Adds `products.video_url` and seller video bucket/policies | Existing `public.products`; seller identity/folder convention should be checked against seller profile/auth design |

## 2. Recommended dependency order

This is a **provisional dependency order inferred from the SQL contents**, not a verified production migration history.

1. **Baseline schema prerequisite (not in visible SQL inventory):** confirm `public.products`, `public.affiliate_clicks`, and any seller-profile objects already exist, along with their columns and RLS policies.
2. `supabase-admin-setup.sql` — establishes `is_kini007_admin()` and the admin allowlist used by later policies. Create the intended Auth user and add its UUID to `admin_users` only after owner confirmation.
3. `supabase-advanced-products-video-ads.sql` — adds product fields, `product_categories`, `video_ads`, and media storage policies.
4. `enterprise-category-system.sql` — expands and normalizes the category system. This ordering is supported by the fact it can reuse the category table from step 3 and normalizes the earlier starter slugs.
5. `catalog-category-mapping.sql` — explicit dependency: after `enterprise-category-system.sql`; maps existing product category values and installs the sync trigger.
6. `affiliate-commission-tracking.sql` — after admin setup and the base products table.
7. `affiliate-commission-delete-policy.sql` — after affiliate commission tracking.
8. `involve-asia-click-subid.sql` — only after confirming the existing `affiliate_clicks` table and its expected columns.
9. `seller-marketplace-setup.sql` — **blocked** until the seller profile schema is located and its `user_id` and `is_active` columns are verified.
10. `seller-product-video-setup.sql` — can follow the base product schema; coordinate with the video field and bucket introduced in step 3 before deciding whether it is redundant.

## 3. Important overlaps and blockers

- **Category migration overlap:** files #2 and #3 both create/manage `product_categories`; file #2 seeds legacy starter categories, while file #3 normalizes and expands them. Do not treat them as independent fresh installs or reorder without schema review.
- **Product video overlap:** files #2 and #9 both add `products.video_url`. The column addition is guarded by `IF NOT EXISTS`, but the storage buckets and policy names differ. Decide which media bucket is canonical before applying either to production.
- **Seller prerequisite missing:** file #8 references `public.seller_profiles`, but no visible SQL file creates that table. It cannot be safely ordered until that schema is found or supplied.
- **Affiliate click prerequisite missing:** file #7 alters `public.affiliate_clicks`, but no visible SQL file creates that table.
- **Admin prerequisite:** files #2, #3, #5, #6 and #8 rely on `public.is_kini007_admin()`, defined in file #1.
- **Potential RLS review:** file #1 creates product write policies but does not itself enable RLS on `public.products`; file #8 enables it. The actual live RLS state and existing policies must be inspected before any deployment.
- **Policy semantics:** category policies in files #2 and #3 are recreated by name. Their combined behavior and public/admin visibility should be reviewed as a single policy set.
- **No migration ledger:** the repository files do not establish which SQL scripts have already been applied to the live Supabase project. The Supabase dashboard previously showed “No migrations”; this does not prove that no SQL was run manually.
- **Preflight file:** `KINI007_Migration_Preflight.sql` was not found at the repository root on the inspected `main` tree.
- **Archives not inspected:** ZIP files in the repository may contain additional SQL or schema material. They are outside this nine-file visible `.sql` inventory and have not been unpacked/reviewed.

## 4. Production execution status

- [x] Enumerated all visible `.sql` files in the inspected source tree.
- [x] Read the contents of all nine visible SQL files.
- [x] Drafted a provisional dependency order.
- [ ] Identify and inspect baseline schema and any SQL inside repository archives.
- [ ] Verify live tables, columns, constraints, functions, triggers, RLS policies, storage buckets and migration history.
- [ ] Resolve seller-profile and affiliate-click prerequisites.
- [ ] Review category/video storage overlaps and prepare rollback instructions.
- [ ] Obtain explicit owner approval.

**No SQL has been run. No production data, schema, storage, or settings have been changed. This inventory is not a production execution authorization.**
