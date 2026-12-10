# KINI007 Enterprise Finance Architecture
Version: 1.0 (foundation blueprint)
Status: Design baseline — not yet connected to production accounting or live payment processing

## Objective
Build a durable, auditable finance platform that can support KINI007 from a Bangladesh-first marketplace to a multi-country, multi-currency, multi-entity business. The design is intended to remain extensible; no software design can guarantee compatibility for 50 years, so use versioned interfaces, migrations, backups, and periodic security reviews.

## Non-negotiable business rules
1. Existing membership plans (Starter, Growth, Business), durations (monthly, quarterly, half-yearly, yearly), and approved prices remain unchanged.
2. Seller gross merchandise value (GMV) is not KINI007 revenue. Only the configured platform commission is marketplace revenue. Current commercial rule: 10%, applied according to the existing commission policy.
3. Affiliate commission:
   - pending: memorandum / pipeline only; not recognised as receivable or received income;
   - approved: receivable, subject to the applicable contract and accounting policy;
   - paid: cash/bank receipt only after settlement is confirmed and reconciled.
4. Membership payment is not received income until verification succeeds. Approval must be backed by gateway verification or documented manual evidence.
5. Never create income twice for the same source transaction. Every financial event needs a stable source reference and idempotency key.
6. Posted accounting entries are immutable. Corrections use reversal and replacement entries, never silent edits or deletes.

## Admin navigation
Top-level menu: **Accounts & Finance**
1. Chart of Accounts
2. Income Ledger
3. Expense Ledger
4. Account Head Report
5. Financial Summary
6. Payment Gateway Settings

Recommended additional controls inside the finance workspace (not separate top-level items initially): Bank & Cash Accounts, Reconciliation, Receivables & Payables, Tax Configuration, Accounting Periods, Audit Log, Export & Backup.

## Accounting foundation
Use double-entry accounting, not independent editable income/expense totals.
- Chart of Accounts is hierarchical and supports account code, account name, account type, parent account, normal balance, currency policy, tax mapping, active state, and effective dates.
- Every posted journal entry balances in the legal entity's functional currency: total functional debits equal total functional credits. A journal may contain lines in different transaction currencies, so the transaction-currency amounts are not summed across currencies or required to balance independently by currency. Each line preserves its original transaction amount and currency; where conversion is required, its functional amount must equal the transaction amount multiplied by the recorded FX rate and rounded to the functional currency's minor-unit precision.
- Journal lines carry legal entity, branch/country where applicable, account, counterparty, source module, source record, transaction currency, functional currency, FX rate snapshot, debit/credit, tax code, and dimensions (e.g. marketplace, affiliate, membership). Define FX rate as functional-currency units for one unit of transaction currency; preserve the rate source and timestamp. When transaction and functional currencies are the same, the rate must be 1.
- Financial reports are generated from posted journal lines. Draft, pending, failed, and unverified events are excluded.
- Closed accounting periods cannot accept ordinary backdated postings. Corrections require controlled adjustment entries and audit approval.
- Store timestamps in UTC; render in the user/entity timezone. Keep transaction date, posting date, settlement date, and value date distinct.


### Foreign-currency and journal-balancing policy

- **Functional currency** is the legal entity's accounting/reporting currency. The foundation requires each journal header and its lines to use that entity's functional currency.
- **Transaction currency** is the currency in which an individual source amount was denominated. Different lines in one journal may have different transaction currencies.
- **FX-rate convention:** `fx_rate` means functional-currency units per one transaction-currency unit. For example, if one USD converts to 110 BDT, record 110 when BDT is the functional currency and USD is the transaction currency.
- For each line, calculate the functional debit or credit as the transaction debit or credit multiplied by the recorded FX rate, rounded to the functional currency's configured minor-unit precision. The line must have only one debit/credit side in each currency.
- **Journal-level balancing is performed in functional currency only:** sum(functional_debit) must equal sum(functional_credit). Do not add USD amounts to BDT amounts, and do not require each transaction currency to balance independently in a mixed-currency journal.
- For same-currency lines, transaction currency must equal functional currency and FX rate must be 1.
- Preserve the original transaction amount, transaction currency, FX rate, FX source, and FX timestamp for auditability. FX differences caused by settlement or remeasurement require separately designed accounting entries; do not silently overwrite the original rate.
- FX rates, precision, and rounding policy must be confirmed by the accountant before live posting. The current foundation enforces line conversion and functional-currency balancing; it does not implement period-end revaluation.

## Suggested account groups
- Assets: bank, cash, gateway clearing, accounts receivable, seller/affiliate receivable (only when earned and approved), prepaid expenses, tax recoverable.
- Liabilities: seller payable, affiliate payable, refunds payable, gateway fees payable, tax payable, deferred membership revenue (where revenue is earned over the subscription term).
- Equity: owner capital, retained earnings, current-year earnings.
- Income: platform commission, membership revenue, affiliate income, advertising/other income.
- Expenses: gateway fees, refunds/chargebacks, hosting/software, marketing, payroll/contractors, professional fees, bank charges, taxes and duties.

Account heads are configurable; these are starter groups, not hard-coded limits.

## Recognition and posting matrix
| Business event | Operational state | Accounting treatment |
|---|---|---|
| Affiliate commission | Pending | No recognised receivable or received income; optional non-ledger pipeline metric |
| Affiliate commission | Approved/earned | Debit affiliate receivable; credit affiliate income, only if contract and accounting policy support recognition |
| Affiliate commission | Paid and matched to bank | Debit bank; credit affiliate receivable |
| Membership payment | Submitted/pending | No received income; payment clearing is not credited |
| Membership payment | Verified/approved | Debit gateway/bank clearing; credit deferred membership revenue or membership income according to service-delivery policy |
| Membership settlement | Settled/reconciled | Debit bank; credit gateway clearing, net of separately recorded gateway fees |
| Seller order | Paid/fulfilled | Record only KINI007's earned platform commission as revenue; seller proceeds are a liability/pass-through, not KINI007 revenue |
| Seller payout | Paid and confirmed | Debit seller payable; credit bank |
| Refund/chargeback | Confirmed | Reverse the original revenue/liability/fee treatment using linked reversal entries |

Important: membership cash receipt and membership revenue recognition are different concepts. If a subscription provides service over time, recognise revenue over the service period and keep the unearned portion as deferred revenue. A qualified accountant should confirm local statutory treatment and tax rules.

## Payment Gateway Settings
One provider-neutral integration layer with adapters for each provider. Provider availability depends on KINI007's legal entity, country, merchant approval, and provider terms.
- Provider profile: provider code, display name, country, supported currencies, payment methods, environment (sandbox/live), status, merchant account reference, webhook endpoint identifier, settlement currency, fee policy, and verification state.
- Credentials: store only in server-side secret storage (e.g. Supabase Edge Function secrets / managed secret vault). Never store secret keys in browser JavaScript, public tables, GitHub, or client-readable settings.
- Frontend settings may show masked values and credential status, never secret values.
- Payment flow: create payment intent server-side -> redirect/tokenise with provider -> receive signed webhook -> verify signature and provider transaction status server-side -> deduplicate by provider + transaction ID -> record immutable payment event -> create accounting journal only when eligible -> reconcile settlement against bank statement.
- Manual bKash/bank transfer remains a controlled fallback with reference number, evidence, reviewer identity, approval timestamp, and duplicate-reference checks.
- Support retries safely. Webhook processing must be idempotent and tolerate duplicate/out-of-order delivery.
- Never switch to live mode until merchant onboarding, webhook verification, refund flow, settlement testing, and reconciliation tests pass.

## Financial Summary definitions
- Total Income: recognised income from posted journal entries for the selected period (not pending commissions or gross seller sales).
- Total Expense: recognised expenses from posted journal entries for the selected period.
- Net Profit: recognised income minus recognised expenses; show before/after tax separately where configured.
- Receivable: outstanding posted receivables, excluding pending/unapproved amounts.
- Payable: outstanding posted liabilities due to sellers, affiliates, providers, tax authorities, and other counterparties.
- Cash & Bank: reconciled bank/cash balances; show gateway clearing separately.
- Always show reporting currency, date range, legal entity, and whether values are cash-basis or accrual-basis.

## Security, audit, and governance
- Enforce admin roles and least privilege server-side (viewer, accountant, finance manager, payment operator, auditor, super admin).
- Require MFA for privileged finance roles where available; require dual approval for refunds, payouts, manual journals, and credential/live-mode changes above configured thresholds.
- Append-only audit log records actor, action, entity, record ID, timestamp, reason, and before/after metadata with secrets redacted.
- RLS must deny access by default. Do not rely on hidden admin buttons as authorization.
- Separate production and test credentials/data. No live payment credentials in source control.
- Daily encrypted backups, point-in-time recovery where available, restore drills, retention policy, exportable audit records, and documented incident response.
- Keep accounting records and payment evidence according to applicable Bangladesh law and the laws of each future operating jurisdiction.

## Extensibility and data design
Use stable internal IDs and provider-neutral interfaces. Do not use provider names as database logic. Keep legal entity, country, currency, timezone, tax regime, and accounting policy as explicit dimensions. Use ISO 4217 currency codes and store money in integer minor units or exact NUMERIC decimals, never floating-point. Preserve FX rate, source, and timestamp used for every conversion. FX rates use functional-currency units per one transaction-currency unit. Round converted functional amounts to the functional currency's minor-unit precision; journal balancing is performed in functional currency, not independently per transaction currency. Use schema migrations and API versioning; avoid destructive changes. Add new countries/providers through adapters and configuration rather than rewriting ledger logic.

## Delivery roadmap
### Phase 0 — repository and database audit
Inventory current schema, RLS policies, admin authorization, membership payment RPC, seller commission calculation, affiliate status transitions, and deployment process. Back up database and test environment before changes.

### Phase 1 — safe finance foundation
Create additive migrations for entities, currencies, chart of accounts, accounting periods, journal headers/lines, source-event idempotency, audit log, and role permissions. Seed starter account heads. Add posting/reversal functions and balance/immutability tests.

### Phase 2 — operational integrations
Connect membership approval, affiliate approval/payment, platform commission, seller payout, refund, and expense workflows to journal posting. Reconcile each source record against its journal entry. Do not change existing plans or commission policy.

### Phase 3 — finance workspace
Build the six menu sections with filters, pagination, CSV/PDF export, account-head reports, accrual/cash views, receivable/payable aging, and period close.

### Phase 4 — gateway adapters
Add provider configuration UI, secret management, server-side payment intent, signed webhooks, verification, refunds, duplicate protection, and settlement reconciliation. Enable providers only after merchant credentials and compliance approvals exist.

### Phase 5 — scale and governance
Add multi-entity consolidation, intercompany accounting, tax engines, localized invoices, advanced permissions, anomaly detection, disaster recovery drills, and external audit exports as business needs justify them.

## Acceptance tests before production
- Pending affiliate commission never appears in recognised income or receivables.
- Approved affiliate commission appears once in receivables; paid commission clears the receivable once.
- Unverified membership payment never appears as received income.
- Duplicate webhook or manual reference cannot create duplicate payment or journal entries.
- Seller GMV is never reported as KINI007 revenue; only the earned platform commission is.
- Every posted journal balances; posted entries cannot be edited or deleted.
- Refunds and chargebacks create linked reversals.
- Closed periods reject ordinary backdated postings.
- Unauthorized users cannot read credentials, ledgers, or finance reports through direct API calls.
- Restore from backup and reconcile a sample month before go-live.

## Important implementation boundary
This document is the approved architecture baseline only. It does not claim that database migrations, admin screens, payment integrations, or live transactions have been implemented. Those require schema/RLS inspection, additive migrations, tests, and provider credentials. The next implementation step is Phase 0 against the current Supabase project and repository.
