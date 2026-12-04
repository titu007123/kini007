# KINI007 — Final Database Readiness Review

**Date:** 2026-12-05  
**Branch:** `feature/enterprise-finance-foundation`  
**Decision:** **STAGING BLOCKED — remediation and same-snapshot verification required**  
**Production:** No changes made. Do not run the draft migration in production.

## 1. Executive decision

The owner has completed additional read-only Supabase preflight checks and supplied result exports/screenshots. These newer results clarify several earlier uncertainties, but the evidence is not yet a consistent, complete database snapshot. The Finance Phase 1 migration draft contained a trailing-comma SQL syntax defect; that defect has now been corrected on this branch. The migration has still not been executed or tested.

Proceed with documentation and migration repair only. Do not apply the migration to production or staging until the repaired SQL passes static review and the owner confirms a disposable restored staging project.

## 2. Latest owner-supplied audit evidence

| Area | Latest evidence | Assessment |
|---|---|---|
| RLS state | Video reported 16/16 inspected tables with RLS enabled; all shown had `rls_forced = false` | Positive, but reconcile with full Q1 export and policy inventory from one snapshot |
| Constraints | Latest broad export reported 47 constraints across 14 tables; all shown validated | Useful inventory; earlier export reported 79, so snapshot/export scope differs |
| Indexes | Latest export reported 32 indexes; `products` has 6 indexes including `products_pkey` | Product key uncertainty resolved by later Q9 evidence |
| Functions | 8 public functions reported | Review security-definer functions and grants |
| Function grants | Some functions show `anon` EXECUTE, including admin checks and membership-review RPC | Security review required; do not change grants until dependencies and call paths are mapped |
| Triggers | 5 non-internal triggers reported, enabled | Preserve existing membership, affiliate, price timestamp and category-sync behavior |
| Commerce tables by name | Q8 returned `kini007_membership_payments`, `seller_payment_methods`, `seller_profiles` | No order, payout or refund table was identified by this name search |
| Products constraints | Q9 confirms `products_pkey`, `products_category_id_fkey`, `products_seller_id_fkey` | Product primary key exists; both FKs reportedly use `ON DELETE SET NULL` |
| Operational counts | Q10 execution showed “Success. No rows returned” | Cannot yet conclude all three tables are empty because the supplied screenshot does not show the complete selected SQL and full result context |

## 3. Reconciliation items

Earlier exports and the latest preflight outputs do not match in scope/counts:
- Earlier constraint export: 79 rows; latest: 47.
- Earlier index export: 21 rows; latest: 32.
- Earlier trigger event rows: 7 across 3 trigger names; latest trigger inventory: 5 trigger names.
- Earlier schema export omitted columns for policy-bearing tables; latest schema inventory must be checked in full.
- RLS inventory reported 16 enabled tables, while the policy export covers 13 tables.

These differences may be due to different query versions, database state, export selection, or project/snapshot timing. They are not proof of database corruption. Before staging, collect Q1–Q8 again in one session and preserve the full result exports, including column headers and row counts.

## 4. Business workflow boundaries

### Membership
Existing plans and durations remain unchanged:
- Plans: Starter, Growth, Business.
- Durations: monthly, quarterly, half_yearly, yearly.
- Official pricing remains in `kini007_membership_prices`.

A membership status change alone is not sufficient evidence of cash receipt. Accounting needs verified tender amount, currency, payment evidence, reviewer/provider reference and settlement state.

### Affiliate
The user has confirmed that the current affiliate product catalog was manually imported using their personal affiliate IDs. The target product acquisition design is:
- Amazon: API/feed import, subject to approved access.
- AliExpress: API/feed import, subject to approved access.
- Involve Asia: API/feed import, subject to approved access.
- eBay: excluded.

Product import is not itself commission income. Recognize commission only according to verified network status, contractual terms and settlement evidence. Preserve source network order identifiers and idempotency.

### Seller products
Sellers will upload and manage their own personal products through the seller dashboard, subject to the existing approval/access workflow.

### Seller orders, 10% commission and payouts
The repository review did not establish a source-of-truth order, commission calculation, payout or refund workflow. The current published refund policy says customers pay independent sellers directly and sellers handle fulfillment/refunds; KINI007 does not hold product-sale funds. Therefore:
- Do not post seller payable, payout, or 10% platform commission journals from product rows alone.
- Preserve the approved 10% commercial rule, but do not automate its accounting until the actual order event and settlement model are defined and reconciled with the public policy.

## 5. Migration draft static-review blocker

The current draft file `supabase/migrations/20261204000100_finance_foundation_draft.sql` previously contained a syntax defect in the `finance.journal_lines` table definition: a trailing comma after the final table constraint. This has been corrected in commit `75e5ac786dc7d46e849fc6af18464ef2b488c846`.

This is a source edit only, not proof of SQL validity. The migration has not been executed. Additional static and staging review is still required, including:
- PostgreSQL syntax validation and object dependency checks.
- Function ownership and SECURITY DEFINER behavior.
- Role grants and Supabase service-role/BYPASSRLS behavior.
- Journal posting invariants, functional-currency balancing and FX validation.
- Reversal invariants and concurrent posting/idempotency behavior.
- Smoke-test completeness and rollback behavior.

Do not run the current draft.

## 6. Phase 1 design boundary

The finance domain remains additive and separate:
- Separate `finance` schema.
- Currency and legal-entity configuration.
- Chart of accounts and accounting periods.
- Idempotent source-event registry.
- Journal headers and lines with double-entry balancing.
- Append-only audit log.
- Server-side posting authorization and immutable posted journals.

Do not alter:
- Existing membership plans, durations or prices.
- Existing product/category data and seller upload workflows.
- Existing affiliate import behavior.
- Existing 10% seller commission policy.

Payment gateway adapters, credentials, signed webhooks, membership payment integration, affiliate commission posting, seller settlement and payout integrations are later steps after their source workflows are verified. Gateway secrets must remain server-side.

## 7. Required gates before staging

1. Re-export Q1–Q8 from the same Supabase project and same session/snapshot; reconcile row counts and the schema/RLS inventory.
2. Obtain and inspect the full Q2 column inventory, including seller/store/video tables.
3. Confirm Q10 by running the entire statement and exporting the full result with headers. Empty status tables are possible, but must be demonstrated rather than inferred from a partial screenshot.
4. Confirm a restorable backup and a disposable staging project. No backup/restore evidence has yet been supplied.
5. Repair the migration syntax and perform a full static review.
6. Apply only to disposable staging after explicit owner approval; run smoke tests and security/reversal/idempotency tests.
7. Obtain explicit approval before any production deployment.

## 8. Current readiness

| Gate | State |
|---|---|
| Repository source review | Complete |
| Latest Q3–Q9 evidence reviewed | Partial / reconcile snapshots |
| Full Q2 schema review | Pending |
| Q10 full-result confirmation | Pending |
| Backup and restore verification | Pending |
| Migration syntax repair | <span>Syntax edit committed; execution unverified</span> |
| Full static review and PostgreSQL validation | Blocked |
| Disposable staging test | Not started |
| Production deployment | Not approved |

**Final decision: Do not execute any migration yet.** The next safe action is to reconcile the same-snapshot metadata and verify backup/restore, then repair and test the draft in a disposable staging project.
