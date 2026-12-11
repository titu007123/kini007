# KINI007 Production Deployment Preparation

Status: preparation only. No production deployment or database migration is authorized by this file.

## Release control
- Source branch: `main`
- Preparation branch: `release/production-preparation`
- Production branch must remain unchanged until owner approval.
- Do not merge this branch into `main` as part of preparation.

## Known repository configuration
- Static frontend is configured for GitHub Pages at `https://titu007123.github.io/kini007/`.
- Frontend Supabase configuration is in `supabase-config.js` and uses a browser publishable key.
- Never place a Supabase secret/service-role key in browser code or commit it to Git.
- `catalog-category-mapping.sql` is present in the repository and contains an additive transaction that alters `public.products`, adds a category foreign key/index, maps legacy category values, creates `kini007_sync_product_category_fields()`, and creates trigger `trg_kini007_sync_product_category_fields`.
- This SQL has not been executed or validated as part of this preparation.

## Inventory limitations
- A complete ordered migration inventory has not yet been established.
- Files previously discussed but not found at the repository root include `KINI007_Migration_Preflight.sql`; do not assume it exists on `main`.
- SQL migration dependencies, applied migration history, database schema state, RLS policies, Edge Functions, secrets, and backup/restore evidence remain unverified.

## Deployment gates (not yet satisfied)
- [ ] Complete repository SQL/migration inventory and dependency order.
- [ ] Reconcile migration files against the live Supabase schema and migration history.
- [ ] Confirm current production backup and restore evidence.
- [ ] Review RLS policies, grants, triggers, functions, indexes, and storage policies.
- [ ] Confirm all required Supabase project URL/key settings and Edge Function secrets without exposing secrets.
- [ ] Confirm GitHub Pages build/source settings and custom-domain/DNS state, if applicable.
- [ ] Run the owner-approved staging validation plan.
- [ ] Record rollback steps and recovery owner.
- [ ] Obtain explicit owner approval for production deployment.

## Change restrictions
Until all gates are satisfied and the owner explicitly approves:
- Do not run SQL against production.
- Do not change production Supabase settings, secrets, or data.
- Do not merge this preparation branch into `main`.
- Do not describe the release as tested, verified, or deployed.
