# KINI007 Source-to-Target Schema Mapping & Gap Analysis — Draft 1.0

**Status:** Read-only source reconciliation; design findings for owner/developer/accountant review  
**Repository:** `titu007123/kini007`  
**Branch receiving this document:** `release/production-preparation`  
**Application source audited:** `main` at commit `690e415319be3e7f05c7272f8a4b1f0fb7761646` (as recorded in the existing application access inventory)  
**Preparation source reviewed:** `release/production-preparation` at commit `fd2dd32f8339cde802f61589b3cb5bf580d4724f`  
**Evidence basis:** Repository SQL, JavaScript call sites, existing read-only audit documents, and previously owner-supplied database exports summarized in those audit documents. No direct Supabase database connection or SQL execution was used for this document.

> **Important:** This is a mapping and gap analysis, not a live-schema certification. Repository source and earlier owner-supplied exports are different evidence classes. Exact current columns, constraints, indexes, triggers, grants, RLS composition and data quality must be re-exported from the intended Supabase project before any migration is written.

---

## 1. Executive conclusion

KINI007 already has operational tables for products, sellers, membership, affiliate click tracking, affiliate-network commission imports, stores and video ads. However, the reviewed source does **not** establish an existing general ledger, journal engine, Chart of Accounts, seller payout ledger, payout batch subsystem, bank reconciliation subsystem or complete order/payment accounting source.

The most important semantic distinction is:

- Existing `affiliate_commissions` is an **affiliate-network commission import/tracking table**. Its source SQL includes `platform`, `network_order_id`, `commission_amount`, `currency`, `click_ref`, and `source_file`. The admin UI imports network commission CSV files.
- KINI007's proposed 10% **marketplace seller commission** is a different financial stream. It is the platform's commission on seller product transactions and creates a seller payable/payout obligation. The reviewed application inventory does not show an order table or a seller payout ledger that can safely support this stream.

Do not reuse `affiliate_commissions` as the marketplace seller commission ledger. That would mix external affiliate earnings with seller marketplace liabilities and make reconciliation unreliable.

**Overall assessment:** The new Finance Architecture is a target design only. A source-to-target implementation is not ready for executable DDL. First establish the authoritative order/payment source and obtain a fresh schema export; then design the minimal additive schema.

## 2. Evidence classification

| Evidence class | What it supports | Limitation |
|---|---|---|
| Repository SQL source | Objects and columns explicitly defined in the inspected SQL files | Several current tables are not created by visible repository SQL; scripts do not prove what is deployed |
| Browser JavaScript | Actual client-side table/column operations in the inspected source | Does not show all server-side, Edge Function or external integrations |
| Existing read-only audit docs | Prior owner-supplied table inventory, policy, privilege and function exports | Evidence is owner-supplied and historical; must be refreshed before migration |
| Static inference | Proposed mapping and gaps based on source call sites | Must not be treated as verified Production schema |

The prior owner-supplied inventory recorded 15 public base tables:
`admin_users`, `affiliate_clicks`, `affiliate_commissions`, `kini007_country_categories`, `kini007_flat_migration_backup_categories`, `kini007_flat_migration_backup_products`, `kini007_membership_payments`, `kini007_membership_prices`, `kini007_memberships`, `product_categories`, `products`, `seller_payment_methods`, `seller_profiles`, `stores`, and `video_ads`.

The 15-table list is a prior owner-supplied export, not a live re-query performed for this report. It does not include a visible `orders`, `payments`, `seller_payouts`, `finance_accounts`, `finance_journals`, or `finance_journal_lines` table.

## 3. Source-to-target mapping

### 3.1 Existing operational objects

| Existing source object | Source evidence / observed fields or operations | Proposed target use | Mapping decision | Gap / action |
|---|---|---|---|---|
| `products` | Storefront reads active catalogue; admin CRUD; seller CRUD. Seller code reads/writes `id,name,description,category,subcategory,category_id,brand,price,currency,image_url,video_url,product_url,platform,region,is_active,created_at,seller_id`. | Product reference for order line and commission calculation | Reuse as product master only | No order-time price/seller snapshot is evidenced. Add order-line snapshots in a separate authoritative order source; do not calculate historic commission from mutable current product price. |
| `seller_profiles` | Seller code reads/inserts identity/profile data; dashboard reads `user_id,full_name,shop_name,is_active`; membership code reads/updates `country_code,country_name,income_category`. Other profile fields include `phone,address,identity_type,identity_number,identity_document_path`. | Seller identity/dimension and payout ownership reference | Reuse as seller master reference, not as accounting ledger | Sensitive identity fields require column/view/storage controls. Payout beneficiary verification and legal account ownership are not evidenced. |
| `kini007_membership_prices` | Membership UI reads `plan_code,duration_code,amount_usd,pricing_category`; no browser writes observed | Membership price source | Reuse read-only price reference | Need approved price version/effective dates and authoritative server-side price snapshot. UI re-reads amount before submission, but historical price versioning is not evidenced. |
| `kini007_memberships` | UI inserts `seller_id,pricing_category,plan_code,duration_code,amount_usd,status='pending'`; reads `plan_code,duration_code,amount_usd,status,expires_at,created_at` | Membership contract/subscription operational record | Reuse operational source | Membership validity, approval and revenue recognition must be separate. Need exact schema/trigger definition and approved renewal/refund handling. |
| `kini007_membership_payments` | UI inserts `membership_id,seller_id,payment_method,transaction_reference,payer_note,status='pending'`; admin reads queue and calls review RPC | Membership payment submission/verification source | Reuse operational evidence record; do not treat submitted reference as confirmed cash | No verified bank/provider settlement reference, verified amount/currency, reviewer fields or journal linkage were evidenced in UI projection. Inspect exact live schema and RPC before extending. |
| `affiliate_clicks` | Public storefront inserts click events; admin analytics reads them. `involve-asia-click-subid.sql` only adds `click_ref`; table creation not found in visible SQL inventory | Affiliate attribution/marketing analytics | Reuse only for click attribution | Not a financial ledger. Need canonical table DDL and click validation. |
| `affiliate_commissions` | SQL creates fields `id,platform,network_order_id,order_date,product_id,product_name,sale_amount,commission_amount,currency,status,click_ref,source_file,created_at,updated_at`; unique `(platform,network_order_id)`. Admin UI imports CSV, reads, upserts, updates status and deletes. | External affiliate-network commission receivable/income subledger | Reuse only for network commission tracking, after delete/reversal policy review | Must not represent KINI007 seller commissions or seller payable. Add a separate marketplace commission subledger. |
| `admin_users` | Allowlist table with `user_id,is_active,created_at`; admin UI checks current user's row | Admin identity/authorization reference | Reuse for admin allowlist only | Client-side check is not authorization. Finance roles, approval limits and separation of duties are not modeled in the reviewed UI. |
| `stores` | Admin UI reads/inserts store metadata; SQL defines store directory | Affiliate merchant/store directory | No accounting mapping | Store record is not provider settlement, bank account or merchant payable evidence. |
| `product_categories` | Admin and seller/storefront category read/write flows | Product classification dimension | Reuse as catalogue dimension | No direct GL mapping required. |
| `kini007_country_categories` | Membership country-pricing classification reference | Membership pricing dimension | Reuse as reference dimension | Need effective-dated World Bank category snapshots if historical pricing audit requires it. |
| `seller_payment_methods` | Prior database export has table/policies; no direct browser call found in inspected JS | Potential seller payout destination source | Conditional reuse only after schema and ownership review | Confirm whether active or unused; do not assume verified beneficiary. Keep bank details restricted and never expose to public roles. |
| `video_ads` | Admin creates/updates ads; public reads scheduled active ads | Advertising/content | No accounting mapping unless separately monetized | Ad revenue/expense contracts and billing are not evidenced. |
| `kini007_flat_migration_backup_products`, `kini007_flat_migration_backup_categories` | Prior inventory identifies migration backup tables | Archive/rollback evidence only | No operational accounting mapping | Keep out of normal client/API access; confirm retention and owner-only access. |

### 3.2 New target accounting objects

These are proposed logical objects. None was found in the prior 15-table inventory or the reviewed browser source as an established accounting subsystem.

| Proposed target object | Purpose | Source linkage | Priority | Status |
|---|---|---|---|---|
| `finance_accounts` | Approved Chart of Accounts | Owner/accountant-approved COA | P0 | Missing |
| `finance_accounting_periods` | Open/closed posting periods | Finance governance | P1 | Missing |
| `finance_orders` / canonical order source | Immutable financial order header snapshot | Existing order checkout/provider source must first be identified | P0 blocker | Source not identified |
| `finance_order_items` | Item-level price, seller and commission-base snapshot | `products.id` plus order-time snapshot | P0 blocker | Source not identified |
| `finance_payment_events` | Verified payment capture/refund/settlement events | Payment provider or bank evidence | P0 blocker | Source not identified |
| `finance_marketplace_commissions` | KINI007's 10% seller-product commission calculation | Order item + approved commission rule version | P0 | Missing |
| `finance_seller_payables` | Seller liability with pending/approved/paid lifecycle | Marketplace commission and refund adjustments | P0 | Missing |
| `finance_payout_batches` | Weekly payout batch control | Eligible seller payable items | P1 | Missing |
| `finance_payout_items` | Seller-specific payout instructions/results | Batch + seller payable + bank/provider reference | P1 | Missing |
| `finance_refunds` | Full/partial refund workflow and evidence | Original order/payment/commission | P1 | Missing |
| `finance_provider_settlements` | Provider gross/fee/net settlement reconciliation | Provider statement and bank deposit | P1 | Missing |
| `finance_bank_accounts` | Restricted bank-account master | Owner-verified bank details | P1 | Existing five input-slot request is not an implemented table |
| `finance_bank_transactions` | Bank statement movements and matching | Bank statement import/manual evidence | P1 | Missing |
| `finance_fx_rates` | Approved USD/BDT source/rate snapshots | Authoritative rate provider | P1 | Missing |
| `finance_journals` | Journal header and posting status | Validated source event | P0 | Missing |
| `finance_journal_lines` | Debit/credit entries by account | Journal + COA | P0 | Missing |
| `finance_posting_events` | Idempotency and source-event posting registry | Unique source event + rule version | P0 | Missing |
| `finance_reversals` | Immutable reversal/adjustment linkage | Original journal and refund/correction | P0 | Missing |
| `finance_audit_log` | Finance action history | Actor/action/record/reason | P0 | Missing |
| `finance_reconciliation_runs` | Periodic reconciliation and sign-off | Bank/provider/subledger/GL | P1 | Missing |

P0 = prerequisite for a minimally controlled ledger; P1 = required for payout/reconciliation operation. This priority is a design recommendation, not an approved delivery commitment.

## 4. Critical semantic and functional gaps

### GAP-01 — No authoritative product order source identified (Critical)

The reviewed 15-table inventory does not list an `orders` or `order_items` table. The inspected seller product code manages catalogue items, not customer checkout/order lifecycle. The source review does not establish a canonical paid-order event, seller allocation, shipping/discount/tax snapshot, cancellation or delivery event.

**Impact:** The 10% marketplace seller commission cannot be reliably calculated or audited from current product catalogue rows alone.

**Required evidence:** Identify checkout/order tables, provider webhook handler, order status transition source, item-level seller/price snapshot, and any external marketplace/order system.

### GAP-02 — Affiliate network commission is not marketplace seller commission (Critical)

The visible `affiliate_commissions` schema is for imported affiliate network statements, with unique network order ID and platform/click attribution. The UI explicitly describes CSV import from affiliate networks.

**Impact:** Reusing this table for seller payables would mix two different counterparties, revenue streams, currencies and settlement processes.

**Required action:** Keep external network commission tracking separate. Design `finance_marketplace_commissions` only after the order source and commercial rules are approved.

### GAP-03 — No seller payable or payout ledger identified (Critical)

The prior table inventory and reviewed source do not establish seller-level payable balances, payout batches, payout items, bank execution references or confirmed payout state transitions.

**Impact:** Weekly payout and seven-day hold are business rules only; there is no evidenced end-to-end payout accounting workflow.

**Required action:** Create a seller payable subledger and payout batch design after beneficiary verification, hold-start event, payout calendar and approval roles are settled.

### GAP-04 — Membership submission and review are not a full accounting receipt (High)

The membership UI creates the membership and payment in two separate client requests. The payment submission stores a payment method, transaction reference, note and pending status. The admin UI reviews using `kini007_review_membership_payment`.

**Impact:** A failed second request can leave an orphan pending membership. A submitted reference or screenshot is not proof of cash receipt. The reviewed UI does not show a separate provider settlement reconciliation or journal posting.

**Required action:** Consider a single transactional submission function; separately record verified receipt evidence and accounting recognition. Preserve the existing protected review path until its schema/function and authorization are fully reconciled.

### GAP-05 — No General Ledger or journal subsystem identified (Critical)

No `finance_accounts`, `finance_journals`, `finance_journal_lines`, trial-balance or posting-event table was present in the prior inventory or reviewed source.

**Impact:** Double-entry design exists only as documentation; there is no evidence of journal posting, balancing constraints, immutable posted entries or period controls.

**Required action:** Build only after COA, accounting basis, event triggers, and owner/accountant approvals.

### GAP-06 — Payment provider and bank settlement evidence not mapped (High)

The reviewed membership UI collects a manual payment method/reference and the policy discusses Visa/Mastercard, bKash Merchant QR and Payoneer as planned/discussed channels. No provider webhook/settlement reconciliation source was identified in the inspected files.

**Impact:** Actual receipt, gateway fee, settlement date, net bank deposit and failed/duplicate payment states cannot be reconciled from the reviewed UI alone.

**Required action:** Inventory actual provider contracts, server callbacks, settlement exports and bank statements. Do not mark payment channels operational solely because they appear in policy documents.

### GAP-07 — FX conversion is not transaction-auditable yet (High)

Membership UI prices are read from `amount_usd`. The current source does not evidence a transaction-level USD/BDT FX snapshot, locked rate, source, timestamp or final BDT amount charged.

**Impact:** USD display conversion cannot be reproduced reliably for historical checkout/accounting.

**Required action:** Define authoritative FX source and lock event; store rate/source/timestamp and actual BDT amount per transaction.

### GAP-08 — Financial immutability and deletion controls are insufficient for target accounting (High)

The current affiliate analytics UI permits deletion of affiliate commission rows, including paid rows after confirmation; a separate SQL policy enables admin DELETE.

**Impact:** The existing external affiliate commission history can be erased. This behavior is not suitable as the model for posted marketplace accounting entries.

**Required action:** For the new accounting ledger, disallow normal UPDATE/DELETE of posted entries; use reversal/adjustment records. Separately decide how to migrate or preserve historical affiliate commission rows.

### GAP-09 — Finance roles and segregation of duties not modeled (High)

Reviewed admin access uses an `admin_users` active flag. It does not establish finance preparer/approver roles, approval limits or independent payout approval.

**Impact:** Admin UI authorization alone does not provide financial segregation of duties.

**Required action:** Define finance role assignments, approval thresholds and audit requirements before enabling payout or journal posting.

### GAP-10 — Sensitive seller identity and payout destination evidence incomplete (Critical security gate)

Seller registration stores identity number and document path in `seller_profiles` and uploads files to `seller-identity-documents`. The inspected repository SQL inventory does not define this bucket/policies. `seller_payment_methods` exists in prior exports but its exact live usage and columns are not mapped by the inspected client.

**Impact:** Finance architecture cannot safely rely on payout beneficiary records until identity/bank data access is verified.

**Required action:** Confirm the identity bucket is private, inspect all `storage.objects` policies, inspect seller_payment_methods columns and call sites, and verify beneficiary ownership through a controlled process.

## 5. Existing membership workflow mapping

| Workflow step | Current source | Current behavior | Accounting target |
|---|---|---|---|
| Country classification | World Bank API call in `membership.js`; updates seller profile `country_code,country_name,income_category` | UI maps LIC/LMC to category 1, UMC to 2, HIC to 3 | Preserve category used at purchase time; do not retroactively reprice old memberships |
| Plan pricing | `kini007_membership_prices` | Reads `plan_code,duration_code,amount_usd,pricing_category` | Snapshot plan, duration, category and approved price version |
| Membership submission | `kini007_memberships` | Inserts seller, category, plan, duration, amount_usd and pending status | Keep operational subscription record; link to verified payment and journal |
| Payment submission | `kini007_membership_payments` | Separate insert with method, reference, note and pending status | Store verified receipt separately from user-submitted evidence |
| Admin review | `kini007_review_membership_payment` RPC | Admin approves/rejects; UI reports membership activation | Add journal posting only after actual receipt verification and approved recognition rule |
| History | `kini007_memberships` | Seller reads plan/duration/amount/status/expiry | Use for membership subledger; general ledger totals must come from posted journals |

**Known application risk:** Membership and payment inserts are two separate client requests. A transactional server-side function is a candidate improvement, but should be implemented only after confirming existing triggers, constraints, RPC behavior and staging test plan.

## 6. Existing commission domain separation

| Dimension | Existing `affiliate_commissions` | Proposed marketplace commission |
|---|---|---|
| Economic source | Affiliate network statement import | KINI007 marketplace seller product order |
| Counterparty | Affiliate network / advertiser settlement | KINI007 seller |
| Import/source | CSV import | Trusted order/payment event |
| Unique business key | `(platform, network_order_id)` | Order item + commission rule version |
| Amount | Network-reported `commission_amount` | Calculated 10% of approved commission base |
| Currency | Network row currency, default USD | Actual order/settlement currency; KINI007 checkout intended BDT |
| Status | Existing pending/approved/paid/reversed | Proposed pending/approved/paid/reversed with payout linkage |
| Accounting treatment | Affiliate commission receivable/income when earned/verified under approved policy | Product commission revenue plus seller payable, under approved legal/accounting model |

Do not merge these records or share one status field without explicit separate source/type and ledger treatment.

## 7. Recommended source-to-target implementation sequence

| Order | Work item | Prerequisite / exit criteria | Current status |
|---|---|---|---|
| 1 | Fresh schema export | Tables, all columns, types, defaults, PK/FK, unique/check constraints, indexes, triggers, functions, RLS, grants | Required |
| 2 | Identify order/payment source | Actual order tables, checkout path, payment provider and trusted server callback | Critical blocker |
| 3 | Confirm seller payout source | Seller payment methods schema, beneficiary ownership and settlement provider | Required |
| 4 | Resolve owner decisions | FIN-01–FIN-16; especially commission base, hold event, refunds, FX, accounting basis and membership revenue recognition | Pending |
| 5 | Approve COA and posting matrix | Accountant review; exact balanced entries for all events | Pending |
| 6 | Finalize source-to-target data dictionary | Existing column → target field → transformation → null/default → FK → owner | Blocked by 1–5 |
| 7 | Prepare staging-only additive DDL | Migration review, dependency order, rollback and no destructive operations | Not started |
| 8 | Implement server-side workflows | Idempotency, authorization, audit trail, journal atomicity | Not started |
| 9 | Stage tests and reconciliation | All payment/refund/payout/duplicate/security test cases pass | Not started |
| 10 | Production approval gate | Backup/restore, owner approval, security review, change window | Not authorized |

## 8. Exact evidence still required from Supabase

Run the existing read-only reconciliation script in the intended Supabase project and export the result sets. The script is:

`docs/PRODUCTION_SCHEMA_RECONCILIATION_READONLY.sql`

For Finance mapping, the following additional read-only exports are needed if not already covered:

1. All public tables and views, including every column/type/default/nullability.
2. All primary, foreign, unique and check constraints for `products`, `seller_profiles`, membership tables, `affiliate_commissions`, `seller_payment_methods`, and any order/payment objects.
3. All triggers and full definitions of functions used by membership review/validation and any payment webhook.
4. All RLS policies and effective privileges for the financial/seller tables.
5. All Storage buckets and policies on `storage.objects`, especially `seller-identity-documents`.
6. Any Edge Functions, webhook endpoints, server-side jobs or external systems that create orders, receive payments or execute seller payouts.
7. The exact current `seller_payment_methods` schema and whether it is actively used.
8. A sanitized example of each relevant event: paid order, membership payment receipt, refund and seller payout. Remove names, phone numbers, identity numbers, bank account numbers, tokens and other personal/secrets.

Do not paste credentials, service-role keys, payment secrets or unredacted identity/bank details into chat.

## 9. Decisions and cautions

- Do not create a generic `finance_orders` table until the existing checkout/order source is identified. The correct target may be a mapping to an existing external or internal order system.
- Do not calculate commission from the current `products.price` after the sale; preserve transaction-time snapshots.
- Do not post revenue solely because a payment submission row exists.
- Do not mark seller payout paid until confirmed provider/bank evidence exists.
- Do not reuse `affiliate_commissions` for marketplace seller commission.
- Do not change or remove current membership validation/review triggers or restrictive product membership policies during finance schema work.
- Do not run blanket GRANT/REVOKE or RLS changes; the prior privilege audits identified broad effective client privileges and require object-by-object reconciliation.
- Do not deploy this design to Production. All schema work must start in staging/non-production after explicit approval.

## 10. Final assessment

**Existing reusable operational sources:** products, seller_profiles, membership prices, memberships, membership payments, affiliate clicks, affiliate-network commissions, admin allowlist, product categories and country categories.

**Missing or unverified accounting foundations:** canonical orders/order items, verified payment events/settlements, marketplace seller commission subledger, seller payable/payout batches, refunds ledger, Chart of Accounts, journals, journal lines, posting idempotency, bank reconciliation, FX snapshots, finance audit log and period controls.

**Readiness:** Source-to-target mapping is documented at the logical level. Exact field-level migration mapping and executable DDL remain blocked by the missing order/payment source and the need for a fresh live schema export.

**Change-control statement:** No Supabase query was executed for this report. No SQL, Production data, RLS, grants, Storage policies, payment configuration, deployment or main-branch merge was changed.

---

**End of document — KINI007 Source-to-Target Schema Mapping & Gap Analysis, Draft 1.0**
