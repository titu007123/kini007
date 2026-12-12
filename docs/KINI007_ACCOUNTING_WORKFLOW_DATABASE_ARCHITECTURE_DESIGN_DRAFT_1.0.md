# KINI007 Accounting Workflow & Database Architecture — Design Draft 1.0

**Status:** Technical design draft for owner, developer and accountant review  
**Branch:** `release/production-preparation`  
**Related documents:**
- `docs/KINI007_FINANCIAL_POLICY_ACCOUNTING_RULES_V1.0.md`
- `docs/KINI007_FINANCIAL_DECISION_REGISTER_AND_COA_DRAFT_1.0.md`
- `docs/KINI007_JOURNAL_ENTRY_RULES_DOUBLE_ENTRY_DESIGN_DRAFT_1.0.md`

> **Scope restriction:** This is a proposed architecture only. It is not a migration, executable SQL, or authorization to change Production. Existing KINI007 tables and application workflows have not been proven to implement this design. Do not deploy or run DDL from this document without a separate reviewed migration, staging tests, backup/restore evidence and explicit owner approval.

---

## 1. Design objectives

The accounting subsystem should:

1. Preserve a traceable record for every financial event.
2. Separate operational states (pending/approved/paid) from accounting postings.
3. Use double-entry journals only after the owner/accountant formally approves the accounting basis and journal rules.
4. Prevent duplicate postings caused by repeated API requests, webhook retries or background-job retries.
5. Reconcile orders, payment-provider settlements, bank movements, membership receipts, refunds and seller payouts.
6. Restrict sensitive financial and identity data to authorized roles.
7. Keep historical posted records immutable; corrections use linked reversals or adjustments.
8. Support BDT collection and retain the FX evidence used for USD/BDT display conversion.
9. Keep the existing marketplace and membership workflows operational while introducing accounting in a controlled, staged manner.

## 2. Architecture overview

Proposed logical flow:

```text
Storefront / Seller / Admin
          |
          v
Application API / Trusted Server Functions
          |
          +---- Orders & payment events
          +---- Membership submissions & verification
          +---- Refunds / adjustments
          +---- Seller payout batches
          |
          v
Financial event layer (validated, deduplicated)
          |
          +---- Operational subledgers
          |       - Order / commission
          |       - Seller payable
          |       - Membership receipt
          |       - Refund / payout
          |       - Bank / provider settlement
          |
          v
Journal posting service (approved rules only)
          |
          +---- Journal headers
          +---- Journal lines
          +---- Posting / reversal audit
          |
          v
General ledger / Trial balance / Reports
          |
          v
Reconciliation & period-close controls
```

The browser must not write journal headers or journal lines directly. Client applications submit business actions to authenticated, authorized application endpoints. The trusted server-side layer validates the action and records the operational event. A separate posting function creates journal entries from approved event types.

## 3. Logical data domains

### 3.1 Master data

| Proposed table | Purpose | Key controls |
|---|---|---|
| `finance_accounts` | Chart of Accounts | Unique account code; active flag; account type; normal balance; parent account; no deletion after use |
| `finance_accounting_periods` | Open/closed periods | Date range; status; close/reopen authority; prevent posting into closed period |
| `finance_currencies` | Supported currency codes and precision | Currency code; decimal precision; active flag |
| `finance_fx_rates` | FX source/rate snapshots | Source, base/quote currency, rate, effective timestamp, retrieved timestamp, approval/status |

COA codes in the companion draft are provisional. The final COA and account types must be approved before master data is populated.

### 3.2 Operational subledgers

| Proposed table | Purpose | Important relationships |
|---|---|---|
| `finance_orders` or existing order source | Financial snapshot of a product order | Order ID; seller; gross/discount/shipping/tax components; transaction currency; BDT charged |
| `finance_commission_items` | Commission calculation per eligible order item | Order/item; seller; approved base; rate; amount; status; calculation version |
| `finance_seller_payables` | Seller-level payable balances and lifecycle | Seller; source order/commission; pending/approved/paid status; amount |
| `finance_payout_batches` | Weekly seller payout grouping | Batch ID; cut-off; total; preparer; approver; status |
| `finance_payout_items` | Seller-specific payout lines | Batch; seller; payable references; amount; provider/bank reference |
| `finance_membership_receipts` | Membership payment evidence and verification | Membership/payment record; submitted amount; verified amount; reviewer; evidence reference |
| `finance_refunds` | Full/partial refunds and reversals | Original order/payment; amount; reason; approval; status |
| `finance_provider_settlements` | Provider settlement statements and fees | Provider reference; gross; fees; net; bank deposit; reconciliation status |
| `finance_bank_transactions` | Imported or manually recorded bank movements | Bank account; statement reference; date; amount; matched status |

These are logical names, not a mandate to create new tables. Before implementation, map each domain to existing KINI007 tables and identify which records should remain in the current product/membership schema. Avoid duplicating the same source-of-truth data.

### 3.3 General ledger

| Proposed table | Purpose | Key controls |
|---|---|---|
| `finance_journals` | Journal header | Unique journal number; source event; dates; currency; status; created/approved/posted by |
| `finance_journal_lines` | Debit/credit lines | Journal ID; account ID; debit; credit; currency; dimensions/references |
| `finance_posting_events` | Idempotency and posting trace | Unique source event key; event type; posting rule version; journal ID; result |
| `finance_reversals` | Link reversal to original posting | Original journal; reversal journal; reason; actor; timestamp |
| `finance_audit_log` | Sensitive finance action history | Actor; action; object; before/after reference; reason; timestamp |

The ledger must be append-oriented. Posted journal lines should not be updated or deleted through normal application roles. A correction creates a new linked reversal/adjustment.

## 4. Relationship model

Indicative relationships:

- One order can have many commission items.
- One commission item belongs to one seller and one source order item.
- A seller payable is traceable to one or more commission items.
- One payout batch has many payout items.
- One payout item settles one seller's selected payable balance(s).
- One refund references the original order/payment and may create one or more financial adjustments.
- One financial event can create at most one successful journal posting for a given posting-rule version.
- One journal has two or more journal lines.
- Every journal line references one active COA account.
- One provider settlement can match multiple orders/transactions and one or more bank deposits, depending on provider settlement format.

Exact foreign keys, uniqueness constraints and delete behavior must be designed after the existing schema and data are mapped.

## 5. Core workflow designs

### 5.1 Product sale and commission

1. Receive an order/payment event from a trusted source.
2. Verify provider/order reference and final payment status.
3. Store an immutable transaction snapshot: seller, item, amount components, currency, BDT amount, FX snapshot where relevant.
4. Determine commission eligibility only after FIN-01 and FIN-02 are approved.
5. Calculate commission using a versioned rule; store base, rate, rounding method and calculated amount.
6. Create a pending commission/payable record.
7. Create the approved journal only when the approved accounting recognition event occurs.
8. Keep the seven-day hold as a payout eligibility control, not as an undocumented change to the accounting recognition date.
9. Reconcile the order/payment to provider settlement evidence.

Do not infer an order-paid or delivery event from a user-submitted status field. Use trusted provider callbacks or authorized server-side transitions.

### 5.2 Hold expiry and seller payout

1. A scheduled worker selects payable items whose approved hold-start event plus seven days has elapsed.
2. It rechecks refunds, disputes, cancellations, account status and payout restrictions.
3. Eligible items are included in a payout batch.
4. A preparer reviews the batch; an authorized approver approves it under the configured control.
5. The payout is submitted through the approved provider/bank channel.
6. The system records provider/bank reference and final outcome.
7. Only a confirmed successful payout changes the item to Paid and clears the payable.
8. Failed, reversed or unknown outcomes remain in an exception state; do not mark Paid based only on request submission.

The exact hold-start event, payout calendar, threshold, approval roles and retry procedure remain pending FIN-03/04.

### 5.3 Membership payment verification

1. A user submits membership selection and payment evidence.
2. The system creates a pending operational record; submission alone does not prove cash receipt.
3. A reviewer checks actual provider/bank evidence and verifies amount, currency, reference and duplicate status.
4. Approval or rejection is recorded with reviewer, timestamp and reason.
5. Only verified receipt evidence may create a cash/bank receipt posting.
6. Membership revenue recognition follows the approved FIN-08 policy; do not treat verification and revenue recognition as the same event.
7. Rejected but received funds follow an approved refund process.

### 5.4 Refund and commission reversal

1. Create a refund request linked to the original order/payment.
2. Verify refund eligibility and amount; record full/partial classification.
3. Obtain required approval.
4. Record the customer refund obligation and commission reversal under the approved FIN-05 rule.
5. If seller funds were already paid, calculate any seller recovery only under an approved contractual process.
6. Confirm refund execution using provider/bank evidence.
7. Retain original sale, original journal, refund record and reversal journal as linked history.

### 5.5 Provider settlement and bank reconciliation

1. Import or record provider settlement statement.
2. Match provider transaction references to captured customer payments.
3. Identify gross amount, fees, net settlement and settlement date.
4. Match net amount to bank statement credit.
5. Record fee expense once, according to the approved fee timing.
6. Place unmatched items in an exception queue with reason, owner and age.
7. Reviewer signs off the reconciliation period.

## 6. API and authorization boundaries

### Browser/client

Permitted responsibilities:
- Display finance information authorized for the current role.
- Submit an order, payment evidence, refund request or other business action.
- View the user's own seller payable/payout history where policy permits.

Prohibited responsibilities:
- Direct INSERT/UPDATE/DELETE on journal headers or journal lines.
- Directly marking a payout Paid.
- Directly approving a membership payment submitted by the same user.
- Supplying an arbitrary commission amount, FX rate or account code as authoritative.
- Reading unrestricted bank details, identity documents or other sellers' financial records.

### Trusted server-side layer

Must:
- Authenticate user and validate role/ownership.
- Validate state transitions and permitted source events.
- Recalculate commission and amounts from authoritative stored data.
- Validate payment-provider callbacks and signatures where applicable.
- Apply idempotency keys and duplicate detection.
- Create operational subledger records.
- Call a narrowly scoped journal-posting function for approved event types.
- Write audit records and return a safe result to the client.

Service-role credentials must remain server-side. Do not expose them in browser JavaScript, static hosting assets or client configuration.

## 7. Journal posting engine

The posting engine should use a controlled mapping:

| Source event | Posting rule | Preconditions |
|---|---|---|
| Product commission recognized | Product sale/commission journal | Approved FIN-01/02; verified source event |
| Provider settlement | Clearing-to-bank and fee entry | Provider statement and bank evidence |
| Payable eligibility | Pending-to-approved reclassification, if separate GL accounts used | Approved hold event; no blocking dispute/refund |
| Seller payout confirmed | Clear seller payable against bank/provider | Confirmed payout reference |
| Customer refund obligation | Refund payable and commission reversal | Approved refund and approved FIN-05 mapping |
| Membership funds verified | Suspense/receipt entry | Actual receipt evidence; reviewer approval |
| Membership revenue earned | Deferred revenue to revenue, if applicable | Approved FIN-08 recognition schedule |

Each posting rule must have a version number, account mapping, validation conditions and test cases. Never allow the client to select arbitrary debit/credit accounts.

## 8. Data integrity and database controls

Required design controls:

- Primary keys for all records and foreign keys for relationships.
- Unique constraints for provider transaction references where provider semantics allow.
- Unique idempotency key for each source event and posting rule version.
- Check constraint: a journal line cannot have both debit and credit greater than zero; amount must be non-negative.
- Journal-level validation that total debits equal total credits before posting.
- Restrict UPDATE/DELETE on posted journals and lines; use a controlled reversal function.
- Explicit state-transition validation for pending, approved, paid, rejected, failed and reversed.
- Use database transactions so journal header, lines and posting event succeed or fail atomically.
- Use row locking for concurrent payout selection and payment review.
- Store timestamps in UTC and preserve source timezone where relevant.
- Keep monetary amounts in fixed-precision numeric types, not floating-point.
- Store currency code on every monetary record.
- Preserve FX source, rate, timestamp, lock event and BDT amount.
- Avoid cascading deletes for posted financial records.
- Separate test/staging data from Production data.

These are requirements for a future migration review, not executable SQL in this document.

## 9. Security and access model

Proposed role capabilities, subject to reconciliation with existing KINI007 RLS and grants:

| Role | Read | Create/update operational records | Approve/post |
|---|---|---|---|
| Anonymous visitor | No finance records | No | No |
| Seller | Own payable/payout and permitted membership history | Submit own requests/evidence only | No |
| Finance preparer | Assigned financial queues and reports | Prepare reconciliation/payout drafts | No independent final approval where segregation is required |
| Finance approver | Authorized review queues | Limited controlled adjustments | Approve defined actions |
| System posting service | Required source records | Create journals through restricted function | Post only approved event types |
| Owner/auditor | Read all authorized finance records and audit history | Exceptional controlled actions only | Explicitly assigned approval authority |

Do not implement these roles by trusting client-side UI checks. Enforce authorization in database policies and trusted server-side functions. Map them to actual Supabase roles/claims only after a full ACL/RLS review.

## 10. Reporting layer

Initial reports should include:

- Chart of Accounts.
- General Ledger by account and period.
- Journal Register.
- Trial Balance.
- Income and Expense summary.
- Seller Payables Aging: pending, approved, overdue and paid.
- Weekly Payout Batch report.
- Commission calculation and reversal report.
- Membership receipts and verification report.
- Payment Provider Settlement Reconciliation.
- Bank Reconciliation.
- Refund and chargeback register.
- FX conversion evidence report.
- Audit log and exception queue.

Reports must use posted journal entries for general-ledger totals. Operational pending records should be shown separately and not mixed into recognized revenue or paid balances without an approved accounting rule.

## 11. Migration and rollout plan

### Phase 0 — Evidence and design validation
- Inventory existing tables, columns, constraints, indexes, triggers, functions, policies, grants and Storage policies.
- Map existing product, membership, payment, commission and seller payout fields to the logical model.
- Identify source-of-truth ownership and data duplication risks.
- Obtain owner/accountant approval for FIN-01 through FIN-16 and the COA/journal rules.

### Phase 1 — Staging schema design
- Prepare reviewed DDL only after Phase 0.
- Create staging-only schema/tables and indexes.
- Add constraints and restricted posting functions.
- Add RLS/privileges after role and call-site review.
- Do not copy sensitive Production data into staging without an approved masking plan.

### Phase 2 — Application integration
- Implement trusted server-side event handling.
- Integrate idempotency, journal posting, payout state transitions and audit logs.
- Keep browser clients away from journal writes.
- Implement reports from posted journals and operational subledgers.

### Phase 3 — Staging test and reconciliation
Test at minimum:
- Successful order/payment.
- Duplicate webhook and repeated API request.
- Payment failure and provider settlement mismatch.
- Commission calculation boundary/rounding cases.
- Seven-day hold boundary and timezone.
- Full and partial refund.
- Refund after seller payout.
- Membership duplicate, rejected and verified payment.
- Failed/unknown payout and retry.
- Concurrent payout selection.
- Closed-period posting rejection.
- Unbalanced journal rejection.
- Unauthorized seller/admin action.
- Reversal and audit-trail integrity.
- Backup/restore and reconciliation of test ledger totals.

### Phase 4 — Production readiness gate
Production work requires:
- Approved policy and accounting mappings.
- Successful staging test evidence.
- Reviewed migration and rollback plan.
- Backup and restore evidence.
- Security review of grants, RLS, functions, Storage and secrets.
- Reconciliation opening-balance plan, if historical migration is required.
- Explicit owner approval for each Production change.

No Phase 4 action is authorized by this document.

## 12. Open design questions

1. Which current tables are the authoritative source for orders, membership payments, commissions and seller payouts?
2. Is KINI007 legally and contractually the merchant/collector of record for the central collection model, or does the payment provider settle directly to sellers?
3. What trusted backend/Edge Function environment will handle webhooks and posting?
4. Which provider(s) will be used for actual collection and seller payouts?
5. What is the approved accounting basis and membership revenue-recognition method?
6. What is the final commission base and hold-start event?
7. How will existing historical transactions be handled: opening balances, migration, or prospective accounting only?
8. What are the approved finance roles and approval limits?

These questions must be resolved before database schema or posting code is finalized.

## 13. Current status

**Prepared:** Logical architecture, data domains, workflow boundaries, proposed tables, posting controls, access model, reports, rollout phases and approval gates.

**Not done:** No schema migration, SQL execution, code changes, payment integration, journal posting, payout automation, staging test or Production change has been performed as part of this document creation.

**Next recommended artifact:** A source-to-target schema mapping and gap analysis using the actual current KINI007 schema and application call sites. This should precede executable DDL.

---

**End of document — KINI007 Accounting Workflow & Database Architecture, Design Draft 1.0**
