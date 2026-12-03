# KINI007 Phase 0 — Final Gate Review (Evidence-Based)

**Date:** 2026-12-04  
**Branch:** `feature/enterprise-finance-foundation`  
**Status:** Repository review completed; live database gate remains BLOCKED pending metadata verification.  
**Scope:** Review of the five user-supplied Supabase exports and the current repository source on this branch. No live database was accessed and no production changes were made.

## 1. Decision

The repository-level review is complete. The live-database preflight is **not yet cleared**. Do not execute Phase 1 migrations in production until the blockers in Section 6 are resolved.

A safe Phase 1 design can be additive and isolated from commerce tables. However, the current exports contain a schema/RLS mismatch and an apparent missing primary key/index definition for `products`; these must be verified from one consistent database snapshot first.

## 2. Five-export evidence

| Export | Observed records |
|---|---:|
| Schema columns | 100 rows across 12 table names |
| RLS policies | 42 policies across 13 table names |
| Constraints | 79 |
| Indexes | 21 |
| Functions | 8 |
| Trigger event rows | 7, representing 3 trigger names |

### 2.1 Schema/RLS mismatch

Schema export tables (12):
`Samsung Galaxy A55`, `admin_users`, `affiliate_clicks`, `affiliate_commissions`, `kini007_country_categories`, `kini007_flat_migration_backup_categories`, `kini007_flat_migration_backup_products`, `kini007_membership_payments`, `kini007_membership_prices`, `kini007_memberships`, `product_categories`, `products`.

RLS policy export tables (13):
`admin_users`, `affiliate_clicks`, `affiliate_commissions`, `kini007_country_categories`, `kini007_membership_payments`, `kini007_membership_prices`, `kini007_memberships`, `product_categories`, `products`, `seller_payment_methods`, `seller_profiles`, `stores`, `video_ads`.

The following four policy-bearing tables have no column metadata in the supplied schema export: `seller_payment_methods`, `seller_profiles`, `stores`, `video_ads`.

The following schema-export tables have no policy rows in the supplied RLS export: `Samsung Galaxy A55`, `kini007_flat_migration_backup_categories`, `kini007_flat_migration_backup_products`.

A missing policy row does not prove RLS is disabled, and a policy row does not prove RLS is enabled. The supplied query did not export `pg_class.relrowsecurity` or `relforcerowsecurity`. Re-export these values from the same live database snapshot.

### 2.2 Apparent `products` key/index issue

The constraints/indexes export lists only two generated NOT NULL checks for `products`. It does not show a `products` primary-key constraint or any index. This is unusual because application code selects, updates, and deletes products by `id`. It may be an export omission or an actual schema issue. **Verify `products.id` primary-key/unique status and all indexes before creating any finance foreign key or source reference to product rows.**

### 2.3 Duplicate category slug uniqueness

The export shows both a UNIQUE constraint/index named `product_categories_slug_key` and another unique index named `product_categories_slug_uidx`, both on `slug`. Confirm index validity and dependencies. Do not drop either as part of Finance work.

### 2.4 Unknown `Samsung Galaxy A55` table

The table has columns `id`, `created_at`, `category`, `brand`, `Price`, two URL-named columns, `platform`, and `region`. The table name and URL-named columns are atypical. Its purpose, data, and dependencies are unknown. Do not rename, move, or drop it during this project without owner confirmation and a separate data migration plan.

## 3. Source-code review — business workflow

### 3.1 Membership

Repository source confirms:
- `membership.js` reads official amounts from `kini007_membership_prices`.
- Membership plans are Starter, Growth, Business.
- Duration codes are monthly, quarterly, half_yearly, yearly.
- Checkout creates pending rows in `kini007_memberships` and `kini007_membership_payments`.
- The seller submits a payment method and transaction/reference ID. The frontend does not submit a verified actual tender amount or currency.
- `membership-admin.js` calls `kini007_review_membership_payment` after a reviewer confirms that they independently verified the payment.
- The exported RPC locks the payment and membership rows and sets payment to `verified` and membership to `active` on approval.

**Accounting consequence:** Do not infer a real cash receipt from `kini007_memberships.amount_usd` or from an admin status change alone. The finance payment record needs actual tender amount, currency, verification evidence, reviewer/provider reference, and settlement state. Preserve the current membership prices and plan codes.

### 3.2 Affiliate commissions

Repository source confirms:
- CSV import uses upsert on `(platform, network_order_id)` with duplicate-ignore behavior.
- The UI directly updates commission status.
- Paid records cannot have their status changed through the current UI, but the UI still offers permanent deletion, including for paid records.
- The SQL setup grants admin DELETE and defines an admin DELETE policy.
- Status values are pending, approved, paid, reversed.

**Accounting consequence:** Pending remains unrecognised. Approved may become a receivable only when contract and accounting policy permit recognition. Paid clears the receivable only after settlement evidence and reconciliation. Financial corrections must use reversal/adjustment records. Do not remove the existing DELETE workflow blindly until a replacement and data-retention path is deployed.

### 3.3 Seller marketplace, orders, payouts, and refunds

The reviewed repository tree contains seller profile/product management and seller payment-method functionality. The seller dashboard inserts/updates/deletes seller-owned `products`; the inspected code does not contain a customer order checkout, order table integration, seller payout workflow, or a platform commission calculation.

The published `refund.html` states that customers pay independent sellers directly; sellers handle product delivery, returns, refunds, and disputes; KINI007 does not receive or hold customer payments for independent sellers' product sales.

The supplied RLS export references `seller_profiles` and `seller_payment_methods`, but their table columns were not supplied. The source tree does not establish how seller payout account data is stored or used.

**Accounting consequence:** Do not create seller payable or platform commission journals from product rows alone. The current repository evidence does not establish an order event, commission calculation, or payout. Preserve the 10% commercial rule as an owner-approved requirement, but connect it only after the actual source-of-truth transaction and calculation are identified. The current public refund policy and any intended future seller payout/hold-period policy must be reconciled before a seller-settlement module is enabled.

### 3.4 Admin authorization and SECURITY DEFINER functions

The export contains two admin-check functions:
- `is_active_admin()`: SECURITY DEFINER, empty search_path, schema-qualified table reference.
- `is_kini007_admin()`: SECURITY DEFINER, search_path set to public.

The membership review RPC is also SECURITY DEFINER and sets search_path to public. The functions export did not include EXECUTE grants/ACLs. The policies use both admin-check functions.

**Accounting consequence:** Before granting finance roles, inspect function ACLs and policy dependencies. Any new SECURITY DEFINER finance RPC must use a controlled search_path, schema-qualified objects, explicit authorization, and narrow EXECUTE grants. Do not alter the existing admin functions in the same first migration.

## 4. Recommended Phase 1 boundary

Phase 1 should add a separate finance accounting domain and must not alter:
- `kini007_membership_prices`
- existing membership plan/duration codes
- existing 10% seller commission policy
- existing product/category workflows
- existing affiliate import behavior

Initial finance objects should be additive: legal entity/currency configuration, chart of accounts, accounting periods, journal headers, journal lines, idempotent source events, and append-only audit records. Payment provider credentials, live gateway processing, seller payout, and order commission integrations should be later phases after their source workflows are verified.

No automatic posting should be attached to existing membership or affiliate triggers until amount/currency/evidence and transition semantics are confirmed.

## 5. Required live metadata outputs

Run the companion script `supabase/diagnostics/finance-phase0-preflight.sql` in the Supabase SQL Editor. It is read-only and contains separate metadata queries for:
1. Public tables/views and RLS-enabled/forced flags.
2. All public columns.
3. Primary/foreign/unique/check constraints and indexes.
4. Policies.
5. Functions, SECURITY DEFINER status, search_path, and EXECUTE privileges.
6. Triggers.
7. Candidate order/payout/refund/payment/seller table names.
8. Non-sensitive status counts for the relevant operational tables, if present.

Do not export passwords, service-role keys, gateway secrets, identity documents, bank credentials, or full payment references. Function definitions should be checked for embedded secrets and redacted before sharing.

## 6. Phase 0 gate checklist

| Gate | State | Reason |
|---|---|---|
| Repository source inventory | Complete | Current branch tree reviewed |
| Five supplied exports reviewed | Complete | Evidence summarized above |
| Schema/RLS snapshot consistency | Blocked | 4 policy-bearing tables absent from schema export |
| RLS enabled/forced flags | Blocked | Not included in supplied export |
| Products primary key/index verification | Blocked | Export shows no PK/index for products |
| Function EXECUTE ACLs | Blocked | Not included |
| Order/commission/payout/refund workflow | Blocked | No source-of-truth workflow found in reviewed repository |
| Backup and restore verification | Not evidenced | Must be confirmed by project owner |
| Phase 1 production migration approval | Not approved | Gate 0 blockers remain |

## 7. Safe next action

Collect the read-only preflight outputs from the same Supabase project and verify a restorable backup. Once the schema mismatch, product key, grants, and business-event source are resolved, prepare the final Phase 1 SQL migration and tests. Until then, no production migration should be run.
