# KINI007 Enterprise Finance — Database Blueprint & Migration Plan

**Document version:** 1.0  
**Target branch:** `feature/enterprise-finance-foundation`  
**Status:** Design specification only — not a production migration  
**Basis:** Five Supabase exports supplied for this review (schema, RLS policies, constraints/indexes, functions, triggers), plus the previously approved finance architecture baseline.

## 1. Executive decision

Build Accounts & Finance as a separate, additive accounting domain. Existing commerce and membership tables remain the operational source of truth. Finance receives verified business events and posts immutable double-entry journal entries against those events.

Do not turn existing membership, affiliate, product, or seller tables into a ledger. Do not edit or delete posted journal entries. Correct posted accounting with linked reversal and replacement journals.

This blueprint does not guarantee compatibility for 50 years. It establishes stable IDs, versioned interfaces, additive migrations, provider-neutral payment adapters, documented accounting policies, backups, and periodic review so the platform can evolve without repeatedly redesigning its accounting core.

## 2. Evidence inventory and audit findings

### 2.1 Supplied exports

| Export | Observed contents |
|---|---|
| Schema | 12 table names, 100 column rows |
| RLS | 42 policies across 13 table names |
| Constraints and indexes | 79 constraints and 21 indexes |
| Functions | 8 public functions |
| Triggers | 7 event rows representing 3 trigger names |

### 2.2 Schema/RLS inventory mismatch — migration blocker

The schema export contains these 12 tables:

- `Samsung Galaxy A55`
- `admin_users`
- `affiliate_clicks`
- `affiliate_commissions`
- `kini007_country_categories`
- `kini007_flat_migration_backup_categories`
- `kini007_flat_migration_backup_products`
- `kini007_membership_payments`
- `kini007_membership_prices`
- `kini007_memberships`
- `product_categories`
- `products`

The RLS export contains policies for 13 tables. Four policy-bearing tables are absent from the supplied schema export:

- `seller_payment_methods`
- `seller_profiles`
- `stores`
- `video_ads`

Three tables in the schema export have no policy rows in the supplied RLS export:

- `Samsung Galaxy A55`
- `kini007_flat_migration_backup_categories`
- `kini007_flat_migration_backup_products`

This may reflect incomplete exports, views/partitioning, objects created after one export, or another database-state difference. The files do not establish which explanation is correct. Before migration, re-export all public tables, views, columns, RLS-enabled flags, and policies from one consistent database snapshot. Do not assume a missing policy row means RLS is disabled or that a table is safe to expose.

### 2.3 Existing operational model observed

- `kini007_membership_prices` uses a composite primary key: `pricing_category`, `plan_code`, `duration_code`.
- `kini007_memberships` stores seller, pricing category, plan, duration, `amount_usd`, status, start/expiry, and approval metadata.
- `kini007_membership_payments` stores membership/seller references, payment method, transaction reference, payer note, status, and review metadata. The supplied schema does **not** show an actual paid amount or payment currency on this table.
- `affiliate_commissions` stores platform, network order ID, sale amount, commission amount, currency, status, click reference, and source file. A unique index protects `(platform, network_order_id)`.
- `products` stores product price and currency; the supplied export shows seller ID but does not show an order or seller-payout ledger.
- `product_categories` has a parent relationship and two unique indexes on `slug` (`product_categories_slug_key` and `product_categories_slug_uidx`). Confirm whether the duplicate uniqueness enforcement is intentional before any cleanup.
- `Samsung Galaxy A55` is a table name with nine columns and a primary key. Its purpose is unknown from these exports. Do not drop or rename it until its origin and dependencies are established.

### 2.4 Existing functions and triggers observed

Eight functions were exported:

- `is_active_admin()`
- `is_kini007_admin()`
- `kini007_review_membership_payment(uuid, boolean)`
- `kini007_set_affiliate_commission_updated_at()`
- `kini007_sync_product_category_fields()`
- `kini007_validate_membership_insert()`
- `kini007_validate_payment_insert()`
- `update_product_price_timestamp()`

Seven trigger event rows were exported:

- Affiliate commission updated-at trigger on UPDATE.
- Membership insert validation trigger on INSERT.
- Membership payment insert validation trigger on INSERT.
- Product price timestamp trigger on INSERT and UPDATE.
- Product category synchronization trigger on INSERT and UPDATE.

The membership insert validator verifies the authenticated seller, forces pending status, obtains the official amount from `kini007_membership_prices`, and clears approval fields. The payment insert validator verifies seller ownership and pending status, checks the related membership, and clears review metadata.

The exported `kini007_review_membership_payment` function is SECURITY DEFINER. It checks admin authorization, locks the payment and membership rows, requires pending states, and on approval sets payment status to `verified` and membership status to `active` with start/expiry and reviewer metadata. On rejection it marks both records rejected. This is an operational approval flow; it does not by itself prove external gateway settlement or bank receipt.

The two admin-check functions both query `admin_users`, but their SECURITY DEFINER search paths differ: one sets an empty search path and schema-qualifies the table; the other sets `public`. The review function also sets `public`. Standardize and harden these only after checking every dependent policy and RPC grant. SECURITY DEFINER functions should use a controlled search path (prefer an empty search path with schema-qualified objects), narrow EXECUTE grants, and explicit authorization checks.

### 2.5 Confirmed risk and design responses

| Finding | Required response |
|---|---|
| Affiliate commission policy includes DELETE | Remove direct destructive workflow only after dependency review; use reversal/void records and append-only financial history for posted items |
| Membership payment table has no paid amount/currency in export | Store actual tender amount/currency and provider transaction details in a separate finance payment record; never infer actual receipt from membership `amount_usd` alone |
| Membership RPC activates membership after `verified` | Preserve existing workflow initially; add an audited, verified payment event and accounting posting transactionally. For automated gateways, require signed webhook and server-side provider verification before activation |
| Schema and RLS exports disagree | Re-export consistent schema/RLS state before writing migration SQL |
| Duplicate unique slug indexes | Investigate dependencies and index validity; do not drop automatically |
| Unknown `Samsung Galaxy A55` table | Identify ownership, data, and dependencies before any cleanup |
| No journal/ledger tables appear in supplied schema export | Add a separate accounting schema/domain |
| Seller orders, payout workflow, and 10% commission implementation are not proven by these five exports | Inspect actual order schema, commission calculation, payout functions, and RLS before connecting those events to accounting |

## 3. Business invariants to preserve

1. Keep Starter, Growth, and Business membership plans unchanged.
2. Keep monthly, quarterly, half-yearly, and yearly duration codes unchanged.
3. Do not change the existing records or pricing logic in `kini007_membership_prices`.
4. Preserve the existing seller platform commission rule of 10%; do not treat seller gross sales as KINI007 revenue.
5. Pending affiliate commission is not recognised revenue or receivable.
6. Approved affiliate commission may become a receivable only when the applicable network contract and accounting policy support recognition.
7. Paid affiliate commission is cash received only after settlement is confirmed and reconciled.
8. A submitted or pending membership payment is not received income.
9. A verified membership payment and the recognition of membership revenue are separate accounting events. If service is delivered over a subscription term, recognise revenue over that term and hold the unearned portion as deferred revenue, subject to the accountant-approved policy.
10. Every financial source event is idempotent. Duplicate imports, webhooks, retries, or admin clicks must not create duplicate journal entries.
11. Posted journal entries are immutable. Corrections use linked reversal and replacement entries.
12. Existing commerce functions must continue to work throughout the migration.

## 4. Target architecture

### 4.1 Logical domains

- **Commerce domain:** products, categories, seller profiles, stores, orders, memberships, affiliate activity.
- **Payment domain:** payment intents, provider transactions, manual payment evidence, webhooks, refunds, settlement records.
- **Accounting domain:** chart of accounts, accounting periods, journals, journal lines, receivables, payables, reconciliation, reports.
- **Control domain:** finance roles, approval limits, audit log, credential references, migration/version metadata.

Commerce remains the operational source of truth. Payment processing establishes whether funds were authorised, captured, refunded, or settled. Accounting determines when and how an event is recognised in the books.

### 4.2 Suggested database namespace

Use a dedicated schema such as `finance` if Supabase exposure and PostgREST configuration permit it. If the application architecture requires public-schema tables, use a strict `finance_` prefix. The final choice must be tested against Supabase API exposure, RLS, grants, and Edge Function access. Do not expose credential-bearing tables through the client API.

## 5. Proposed database objects

The names below are proposed, not existing objects. Build them through versioned migrations after the blockers in Section 11 are cleared.

### 5.1 Foundation and configuration

**`finance.legal_entities`**
- `id` UUID primary key
- `entity_code` unique, immutable
- `legal_name`, `country_code`, `timezone`
- `functional_currency` ISO 4217 code
- `tax_registration_reference` (sensitive; restrict access)
- `is_active`, `created_at`, `updated_at`

Start with one Bangladesh operating entity only if that reflects the actual legal structure. Do not invent subsidiaries or tax registrations.

**`finance.currencies`**
- ISO 4217 code primary key
- display name, minor-unit precision, active flag

**`finance.chart_accounts`**
- UUID primary key; unique `(entity_id, account_code)`
- account name, account type (asset/liability/equity/income/expense)
- parent account, normal balance, description
- control-account flag, allow-manual-posting flag
- active flag, effective dates, created/updated metadata

Use a configurable hierarchy. Do not hard-code report totals to account names.

**`finance.accounting_periods`**
- entity, period code, start date, end date
- status: open / soft-closed / closed
- close actor/time, reopen reason/actor/time
- unique period per entity and date range

### 5.2 Journal and source-event core

**`finance.journals`**
- UUID primary key; journal number unique per entity
- entity, accounting period, transaction date, posting date
- source module, source record ID, source event ID
- status: draft / posted / reversed
- description, external reference
- created by, approved by, posted by, posted timestamp
- reversal-of journal ID; reversal journal ID
- idempotency key unique within the appropriate entity/source scope

**`finance.journal_lines`**
- UUID primary key; journal ID and line number
- account ID, counterparty ID (nullable)
- transaction currency and functional currency
- transaction debit and credit (exact NUMERIC)
- functional debit and credit (exact NUMERIC)
- FX rate snapshot, FX source, FX timestamp
- tax code, dimensions, memo
- source module/record references where useful

Validation rules:
- A line cannot have both debit and credit greater than zero in the same currency.
- Posted journal totals must balance in the legal entity's functional currency: total functional debits = total functional credits.
- Each line retains its transaction-currency debit/credit and the FX rate snapshot. FX convention: functional-currency units per one transaction-currency unit. Validate the functional amount per line as transaction amount × FX rate, rounded to the functional currency's minor-unit precision; transaction amounts must respect the transaction currency's minor-unit precision.
- Mixed-currency journals are not required to balance independently in each transaction currency. A BDT debit and USD credit can balance after conversion to the entity's functional currency. If transaction and functional currencies match, the FX rate must be 1.
- Use exact NUMERIC or integer minor units; never floating-point for money.
- Journal lines belonging to a posted journal cannot be edited or deleted through application roles.
- The posting RPC must validate and post the journal atomically.

**`finance.source_events`**
- UUID primary key
- source module, source record ID, event type, source event version
- idempotency key unique
- event status: received / validated / posted / ignored / failed
- payload hash and redacted metadata (not raw secrets or unnecessary personal data)
- received/processed timestamps, error code, retry count
- journal ID when posted

This is the deduplication and integration boundary between operational events and accounting.

### 5.3 Payment and gateway domain

**`finance.payment_providers`**
- provider code, display name, country, supported currencies/methods
- environment: sandbox / live
- enabled flag, merchant onboarding status, settlement currency
- webhook endpoint identifier, fee policy reference
- created/updated metadata

**`finance.provider_credential_refs`**
- provider profile ID, secret-vault key/reference, credential version
- last four characters or masked label only, expiry/rotation metadata
- never store raw secret/API keys in a client-readable database table

Actual credentials belong in Supabase Edge Function secrets or a managed secret vault. Frontend settings show masked status only.

**`finance.payment_transactions`**
- UUID, source module/source record ID
- provider ID, provider transaction ID, merchant reference
- payment method, environment, status
- requested amount/currency; captured amount/currency
- actual tender amount/currency for manual transfer
- FX rate snapshot where conversion occurs
- payer reference, verified timestamp, verification method
- refund amount/status, created/updated timestamps
- unique provider + provider transaction ID where present
- idempotency key

Do not add a made-up amount to existing membership payment rows. For old manual records without amount/currency, mark the accounting evidence as incomplete until reviewed.

**`finance.payment_webhook_events`**
- provider, provider event ID, event type, payload hash
- signature verification result, received timestamp
- processing status, retry count, linked payment transaction
- unique provider + provider event ID
- store only the minimum redacted payload needed for audit

**`finance.settlements`** and **`finance.settlement_lines`**
- settlement reference, provider, settlement date, currency
- gross, fee, net amounts; bank reference
- transaction-level allocations and reconciliation state

**`finance.bank_accounts`**
- entity, bank/provider, masked account label, currency
- GL account mapping, active state
- do not store online banking passwords or unrestricted credentials

**`finance.reconciliation_batches`** and **`finance.reconciliation_items`**
- statement period/file reference, imported statement line hash
- matched payment/settlement/journal IDs
- match status, difference amount, reviewer, resolution note

### 5.4 Supporting finance controls

**`finance.counterparties`** — sellers, affiliate networks, payment providers, suppliers, tax authorities, and other payees/payers. Reference existing user/seller IDs where applicable; avoid duplicating personal data.

**`finance.tax_codes`** — jurisdiction, tax type, rate, effective dates, recoverable/payable treatment. Activate only after local tax review.

**`finance.exchange_rates`** — base/quote currency, rate, effective timestamp, source, retrieval time. Preserve the rate used on each journal; never recalculate historic journals using today's rate.

**`finance.audit_log`** — actor, role, action, object type/ID, timestamp, reason, request/correlation ID, before/after metadata with secrets redacted. Append-only to application roles.

**`finance.approval_requests`** — optional workflow for high-risk actions such as refunds, payouts, manual journals, credential changes, and live-mode activation. Support maker-checker separation and configurable thresholds.

## 6. Chart of Accounts starter structure

Create configurable account codes, not hard-coded assumptions. Example groups:

| Group | Example account heads |
|---|---|
| Assets | Bank, cash, gateway clearing, accounts receivable, affiliate receivable, tax recoverable, prepaid expenses |
| Liabilities | Seller payable, affiliate payable, refunds payable, gateway fees payable, tax payable, deferred membership revenue |
| Equity | Owner capital, retained earnings, current-year earnings |
| Income | Platform commission income, membership revenue, affiliate income, advertising/other income |
| Expenses | Gateway fees, refunds/chargebacks, hosting/software, marketing, payroll/contractors, professional fees, bank charges |

Use separate gateway clearing accounts by provider and currency where reconciliation requires it.

## 7. Posting rules and operational integration

All postings must be performed by a trusted server-side function or Edge Function. Client code must never submit arbitrary debit/credit lines.

| Source event | Eligibility | Illustrative journal |
|---|---|---|
| Membership payment submitted | Pending only | No journal |
| Manual membership payment verified | Reviewer confirms evidence and actual amount/currency | Debit cash/bank clearing; credit deferred membership revenue (or accountant-approved immediate revenue policy) |
| Gateway payment captured and verified | Signed webhook + server-side provider status verification | Debit gateway clearing; credit deferred membership revenue |
| Gateway settlement matched | Settlement and bank statement reconciled | Debit bank; credit gateway clearing |
| Gateway fee confirmed | Fee supported by settlement statement | Debit gateway fee expense; credit gateway clearing |
| Membership service delivered over time | Earned portion per approved schedule | Debit deferred membership revenue; credit membership revenue |
| Affiliate commission pending | Pending | No journal; pipeline metric only |
| Affiliate commission approved/earned | Contract and recognition policy permit it | Debit affiliate receivable; credit affiliate income |
| Affiliate commission paid and reconciled | Bank receipt matched | Debit bank; credit affiliate receivable |
| Seller order | Actual order schema and commission calculation verified | Record seller proceeds as liability/pass-through; record only KINI007's earned platform commission as revenue |
| Seller payout confirmed | Payout and bank debit matched | Debit seller payable; credit bank |
| Refund/chargeback confirmed | Linked to original transaction | Post linked reversal/adjustment journal; never erase original |

### 7.1 Existing membership RPC integration

Preserve `kini007_review_membership_payment` behavior during the first migration. Then introduce a controlled versioned RPC or server-side wrapper that:

1. Confirms the caller's finance/payment permission.
2. Locks and validates the pending payment and membership rows.
3. Verifies manual evidence or the provider transaction.
4. Records the verified payment event and actual tender amount/currency.
5. Creates the source event with an idempotency key.
6. Creates and posts the journal atomically where eligible.
7. Updates operational membership state according to the approved workflow.
8. Writes an audit event.

For automated gateways, do not let the browser call the approval RPC. The server must validate the signed webhook and query/verify the provider transaction before activation.

Because the current membership payment table has no amount/currency fields in the export, actual payment amount and currency must come from verified payment evidence/provider data, not be inferred from `kini007_memberships.amount_usd`.

### 7.2 Affiliate commission integration

Retain existing network import and unique `(platform, network_order_id)` protection. Do not treat pending as receivable. When approved, create one receivable event only if recognition is contractually valid. When paid, clear that receivable only after bank/settlement reconciliation. For corrections, add reversal/adjustment events; never delete posted accounting history.

The existing admin DELETE policy for `affiliate_commissions` must be reviewed and replaced with a controlled void/reversal process after confirming current UI/import dependencies. Do not revoke it blindly in the first migration.

### 7.3 Seller commission and payout integration

The supplied exports do not establish the order schema, exact 10% commission calculation, refund handling, or payout workflow. Before wiring seller accounting, inspect the order tables, triggers, RPCs, Edge Functions, and RLS. Preserve the existing 10% commercial rule. The accounting basis is the actual platform commission earned, not the seller's entire sale value.

## 8. Payment Gateway Settings UX

The Accounts & Finance menu retains the six agreed sections:

1. Chart of Accounts
2. Income Ledger
3. Expense Ledger
4. Account Head Report
5. Financial Summary
6. Payment Gateway Settings

Payment Gateway Settings should contain:

- Provider profile and country
- Supported methods and currencies
- Sandbox/live environment
- Merchant/store/account reference (masked where sensitive)
- Credential connection status and last rotation
- Webhook status and last successful signature verification
- Settlement currency and fee policy
- Enable/disable state and onboarding/verification status

Support bKash merchant and card processing through providers for which KINI007 has an approved merchant account and valid credentials. SSLCommerz may be evaluated as a provider option; do not assume availability, pricing, or approval until checked with the provider. Do not store raw credentials in public frontend JavaScript, GitHub, or client-readable tables.

Live mode requires merchant onboarding, server-side credentials, signed webhook validation, transaction verification, duplicate-event tests, refund tests, settlement tests, and a successful reconciliation drill.

## 9. Finance menu and report definitions

- **Income Ledger:** posted recognised income by account head, source, date, entity, and currency.
- **Expense Ledger:** posted expenses with vendor/counterparty, category, tax code, evidence reference, and approval.
- **Account Head Report:** opening balance, period debits, period credits, closing balance.
- **Financial Summary:** recognised income, recognised expenses, net profit, receivables, payables, bank/cash, and gateway clearing.
- **Chart of Accounts:** create/edit/deactivate accounts with safeguards against deleting accounts used by posted journals.
- **Payment Gateway Settings:** provider configuration and health status, not a place to expose secrets.

Every report must display entity, reporting currency, date range, accounting basis, and whether values are posted/reconciled. Pending and unverified amounts must be visibly separate from recognised figures.

## 10. Security and reliability requirements

- RLS deny-by-default for finance tables.
- Separate roles: finance viewer, accountant, finance manager, payment operator, auditor, super admin.
- Enforce permissions server-side; hiding a button is not authorization.
- No direct client INSERT/UPDATE/DELETE on journals or journal lines.
- Use narrowly scoped RPCs for draft creation, approval, posting, reversal, and period close.
- Maker-checker approval for refunds, seller payouts, manual journals, credential changes, and live-mode changes above configured thresholds.
- SECURITY DEFINER functions must have a controlled search path, schema-qualified objects, explicit authorization, and least-privilege EXECUTE grants.
- Store timestamps in UTC; retain business date, posting date, settlement date, and value date separately.
- Use exact NUMERIC or integer minor units; preserve FX rate and source.
- Idempotent webhook and import processing; tolerate retries and out-of-order delivery.
- Daily encrypted backups, point-in-time recovery where available, and periodic restore drills.
- Redact secrets and unnecessary personal data from logs and audit metadata.

## 11. Migration plan — additive and gated

### Gate 0 — confirm the source snapshot (required before SQL migration)

- Re-export all public tables, views, columns, primary/foreign/unique/check constraints, indexes, RLS-enabled flags, policies, functions, triggers, grants, and RPC privileges from one consistent database state.
- Resolve the four RLS tables missing from schema export.
- Identify the `Samsung Galaxy A55` table and the two category backup tables' purpose and dependencies.
- Confirm whether duplicate category slug indexes are redundant.
- Inspect order, seller payout, refund, and commission calculation schemas.
- Inspect deployed frontend/admin code and Edge Functions that call the existing membership RPC.
- Take a verified backup and test restore in a non-production environment.

### Phase 1 — finance foundation

- Create finance schema or prefixed tables.
- Seed currencies and one confirmed legal entity.
- Create chart of accounts and accounting periods.
- Create journals, journal lines, source events, and audit log.
- Add posting, reversal, and period-close functions.
- Add RLS/grants and automated balancing/immutability/idempotency tests.
- No existing commerce workflow changes in this phase.

### Phase 2 — payment records and reconciliation

- Add provider profiles, credential references, payment transactions, webhook events, settlements, bank accounts, and reconciliation.
- Add manual payment evidence workflow.
- Keep all secrets server-side.
- Test sandbox end-to-end before enabling any live provider.

### Phase 3 — source integrations

- Integrate verified membership payments.
- Integrate affiliate commission approval/payment.
- Integrate platform commission only after order/commission code audit.
- Integrate seller payable and payout only after payout workflow audit.
- Integrate expenses and refunds.
- Run dual-read/report comparison before relying on finance reports.

### Phase 4 — Accounts & Finance UI

- Build six agreed menu sections.
- Add pagination, filters, account-head drilldown, CSV/PDF export, date ranges, entity/currency filters, and audit history.
- Make all ledger screens read from posted journal lines, not ad hoc editable totals.

### Phase 5 — production rollout

- Rehearse migrations and rollback in staging.
- Verify backup restore.
- Reconcile a sample period against provider/bank statements.
- Obtain finance/accounting sign-off on recognition and tax policies.
- Enable live provider one at a time.
- Monitor webhook failures, unmatched settlements, duplicate events, and ledger imbalance.

### Rollback principle

All schema changes should be additive and versioned. If a release fails, disable the new integration and UI feature flags while leaving existing membership, affiliate, product, and seller workflows operational. Do not drop new tables or delete financial records as a rollback method. Any data correction after posting must be a reversal/adjustment.

## 12. Acceptance tests

1. Existing membership plans, duration codes, and prices are unchanged.
2. Seller cannot create a membership for another seller or choose an arbitrary price/status.
3. Pending membership payment creates no recognised income.
4. A payment cannot activate membership from a browser-supplied success flag.
5. Duplicate provider webhook creates one payment event and at most one journal.
6. A verified membership payment records actual tender amount/currency from evidence/provider data.
7. Deferred membership revenue is recognised over the approved service period if required by accounting policy.
8. Pending affiliate commission is excluded from receivable and income reports.
9. Approved affiliate commission is posted at most once when recognition criteria are met.
10. Paid affiliate commission clears receivable only after reconciliation.
11. Seller gross sales are not reported as KINI007 revenue; only earned platform commission is.
12. Every posted journal balances in functional currency. Each line's functional amount is validated against its recorded FX rate and currency precision; mixed-currency transaction totals are not separately balanced by currency.
13. Posted journals and journal lines cannot be edited/deleted by normal application roles.
14. Reversal journals reference the original and preserve the original entry.
15. Closed periods reject ordinary backdated postings.
16. Unauthorized users cannot read finance tables, credential references, or provider secrets.
17. Restore from backup and reconcile a sample settlement period successfully.

## 13. Decisions still requiring owner/accountant confirmation

- Confirm legal entity name and whether KINI007 currently operates through one entity.
- Confirm functional/reporting currency and whether membership service is delivered over the full subscription period.
- Confirm local tax treatment, invoice requirements, and record-retention obligations with a Bangladesh-qualified accountant.
- Confirm actual payment methods/providers and merchant onboarding status.
- Confirm whether manual bKash payments are settled to a merchant account or another bank account.
- Confirm order schema, seller commission basis, refund responsibility, seller payout schedule, and hold period against current implementation.
- Confirm accounting treatment for affiliate commissions under each network agreement.

## 14. Implementation boundary

This document is a database and migration blueprint only. It does not claim that new finance tables, RLS policies, UI screens, payment gateways, or production transactions have been implemented. No production database changes are authorized by this document. The next executable deliverable should be a reviewed, additive Phase 1 migration set plus tests, after Gate 0 is cleared.
