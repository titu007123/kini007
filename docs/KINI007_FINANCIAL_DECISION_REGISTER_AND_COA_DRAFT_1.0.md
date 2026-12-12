# KINI007 Financial Decision Register & Chart of Accounts — Draft 1.0

**Status:** Working draft for owner/accounting review; not approved for live posting  
**Branch:** `release/production-preparation`  
**Related policy:** `docs/KINI007_FINANCIAL_POLICY_ACCOUNTING_RULES_V1.0.md`  
**Purpose:** Convert the Version 1.0 commercial rules into an approval checklist and a proposed accounting-head structure.

> Important: The account codes and classifications below are a proposed design, not an existing KINI007 chart of accounts. No journal entries, balances, tax treatments, or accounting basis are asserted as approved.

## Part A — Owner decision register

Each item requires an explicit decision before the relevant automation or accounting treatment is finalized.

| ID | Area | Decision required | Suggested decision framework | Status |
|---|---|---|---|---|
| FIN-01 | Commission base | Is 10% applied to item subtotal before/after discounts? Are shipping and tax excluded? | Define an exact formula and examples for full/partial discounts. | Pending owner approval |
| FIN-02 | Commission trigger | Which event creates the commission: order paid, seller confirms, delivery, or return-window expiry? | Choose one auditable event; distinguish calculation from payout eligibility. | Pending owner approval |
| FIN-03 | Seven-day hold | From which timestamp does the 7-day hold run? | Use a reliable, recorded event timestamp; define timezone and weekend handling. | Pending owner approval |
| FIN-04 | Weekly payout | Payout weekday, cut-off time, timezone, minimum threshold and failed payout retry process. | Set a fixed weekly batch calendar and documented exception process. | Pending owner approval |
| FIN-05 | Refunds | Partial refund, cancellation, chargeback, dispute and negative seller balance treatment. | Reverse commission proportionally where appropriate; preserve original entries and link each adjustment. | Pending owner approval |
| FIN-06 | FX source | Authoritative USD/BDT rate provider and permitted fallback. | Select a named provider and retain source, rate, timestamp and transaction snapshot. | Pending owner approval |
| FIN-07 | FX lock | When is the rate locked: display, checkout, order creation or payment initiation? | Lock the rate used for the actual BDT charge and preserve it with the transaction. | Pending owner approval |
| FIN-08 | Membership revenue | Recognize membership fee at receipt or over the membership term? | Review service/benefit period and applicable accounting basis with an accountant. | Pending owner approval |
| FIN-09 | Membership refunds | Cancellation, unused period, failed verification and duplicate payment rules. | Define eligibility, approval authority, calculation and evidence requirements. | Pending owner approval |
| FIN-10 | Manual payment review | Required bKash/transfer evidence, reviewer role, rejection reason and refund route. | Separate submitter and approver; retain evidence and audit log. | Pending owner approval |
| FIN-11 | Payment channels | Which channels are actually contracted, enabled and approved for live collection? | Record provider, account owner, currency, fees, settlement cycle and operational status. | Pending owner approval |
| FIN-12 | Bank accounts | Purpose of five account slots, ownership, currency and who can view/edit them. | Maintain verified account records with restricted access; do not store credentials. | Pending owner approval |
| FIN-13 | Accounting basis | Cash or accrual basis; single-entry or double-entry; reporting period. | Have the responsible accountant approve the basis and applicable standards. | Pending owner approval |
| FIN-14 | Tax and compliance | Applicable VAT/tax, withholding, invoice and statutory reporting treatment. | Obtain jurisdiction-specific professional review; do not infer rates in software. | Pending professional review |
| FIN-15 | Reconciliation | Frequency, preparer, reviewer and sign-off. | Reconcile provider statements, bank receipts, orders, refunds and seller payouts at least on a defined recurring cycle. | Pending owner approval |
| FIN-16 | Period close | Monthly close date, adjustment authority, locked periods and record retention. | Define close checklist and controlled post-close adjustment process. | Pending owner approval |

### Approval record

For each FIN item, record: decision, rationale, approver, approval date, effective date, and any supporting document. Do not mark an item approved based only on a suggested framework in this draft.

## Part B — Proposed Chart of Accounts

The following structure is a starting point for review. Codes are illustrative and may be changed before implementation.

| Code | Account name | Type | Intended use |
|---|---|---|---|
| 1000 | Assets | Header | Asset group |
| 1010 | Operating Bank — Account 1 | Asset | First verified operating bank account |
| 1020 | Operating Bank — Account 2 | Asset | Second verified operating bank account |
| 1030 | Operating Bank — Account 3 | Asset | Third verified operating bank account |
| 1040 | Operating Bank — Account 4 | Asset | Fourth verified operating bank account |
| 1050 | Operating Bank — Account 5 | Asset | Fifth verified operating bank account |
| 1100 | Payment Provider Clearing | Asset | Amounts receivable from payment providers pending settlement |
| 1110 | Cash/Manual Collection Clearing | Asset | Verified manual collections pending bank reconciliation |
| 1200 | Seller Receivable / Recoverable Balance | Asset | Amount recoverable from sellers, only where legally/contractually valid |
| 2000 | Liabilities | Header | Liability group |
| 2010 | Seller Payables — Pending | Liability | Seller amounts not yet approved for payout |
| 2020 | Seller Payables — Approved | Liability | Seller amounts approved and due for settlement |
| 2030 | Customer Refunds Payable | Liability | Approved refunds awaiting payment |
| 2040 | Membership Deferred Revenue | Liability | Membership receipts relating to future service periods, if accrual treatment is approved |
| 2050 | Tax Payable | Liability | Applicable tax obligations after professional determination |
| 3000 | Equity | Header | Equity group |
| 3010 | Owner Capital | Equity | Owner contributions |
| 3020 | Retained Earnings | Equity | Accumulated results, subject to approved accounting basis |
| 4000 | Revenue | Header | Revenue group |
| 4010 | Product Commission Revenue | Revenue | KINI007's earned product commission |
| 4020 | Membership Revenue | Revenue | Membership income recognized under approved policy |
| 4030 | Other Operating Revenue | Revenue | Other approved operating income |
| 5000 | Direct Costs / Contra-Revenue | Header | Direct transaction-related costs and reversals |
| 5010 | Commission Reversal / Refunds | Contra-revenue | Reversal of previously recognized commission |
| 5020 | Promotional Discounts Funded by Platform | Contra-revenue | Platform-funded discounts, if applicable |
| 6000 | Operating Expenses | Header | Operating expense group |
| 6010 | Payment Gateway Fees | Expense | Gateway/provider fees borne by KINI007 |
| 6020 | Bank and Transfer Charges | Expense | Bank/payment transfer charges |
| 6030 | Technology and Hosting | Expense | Hosting, software and technical services |
| 6040 | Marketing and Advertising | Expense | Marketing costs |
| 6050 | Administrative Expenses | Expense | General administration |
| 6060 | Professional and Compliance Fees | Expense | Accounting, legal and compliance services |
| 6070 | FX Difference — Loss | Expense | Realized/unrealized FX loss only if applicable accounting treatment is approved |
| 7000 | Other Income | Header | Other income group |
| 7010 | FX Difference — Gain | Other income | FX gain only if applicable accounting treatment is approved |

### COA design notes

1. The five bank accounts above are placeholders, not evidence that five accounts exist or should all be active.
2. Do not create a separate ledger account for every seller. Seller-level subledger records should identify individual balances while control accounts summarize them.
3. Pending and approved seller payables may be separate subaccounts or statuses in a seller-payables subledger. The accounting design must avoid counting the same liability twice.
4. Membership deferred revenue is conditional on the approved revenue-recognition policy.
5. Tax payable, FX gain/loss and other conditional accounts must be configured only after the relevant accounting treatment is approved.
6. Account codes are proposed identifiers, not statutory codes.

## Part C — Illustrative transaction mapping (not posting instructions)

These examples show the information the future accounting design must handle. They are not approved journal entries.

| Event | Required accounting question |
|---|---|
| Customer pays for a product | What amount is collected, which provider/bank clearing account receives it, and what portion belongs to the seller versus KINI007? |
| Commission is earned | When does the 10% become revenue, and what is the matching seller payable? |
| Seven-day hold expires | Is the seller payable reclassified from pending to approved, without changing total liability? |
| Seller payout is made | Which approved payable is cleared, and what bank/provider evidence proves payment? |
| Gateway fee is charged | Record as platform expense under the owner-defined rule; do not silently deduct it from seller payable. |
| Product refund is approved | Link the refund to the original order and calculate the commission reversal under the approved refund rule. |
| Membership payment is received | Distinguish received cash, pending verification, approved membership and any deferred revenue treatment. |
| Manual payment is rejected | Record the rejection and determine whether funds were actually received and must be returned. |

## Part D — Required subledgers and reconciliations

The proposed accounting design should maintain separate transaction-level schedules for:

- Product orders and gross collections.
- Commission calculations and pending/approved/paid states.
- Seller payable balances and payout batches.
- Refunds, reversals, disputes and chargebacks.
- Membership invoices/receipts, verification decisions and membership periods.
- Payment provider settlements and gateway fees.
- Bank account transactions and manual payment references.
- FX rates and per-transaction BDT conversion evidence.

At each reconciliation cycle, totals in subledgers should agree to the corresponding general-ledger control accounts. Differences must be investigated and documented; they should not be hidden by editing historical transactions.

## Part E — Implementation gates

Do not implement live posting or payout automation until all of the following are complete:

1. Owner decisions FIN-01 through FIN-16 are recorded or explicitly marked not applicable.
2. An accountant reviews the COA, accounting basis, revenue recognition, refund treatment and tax requirements.
3. Journal-entry rules are approved with worked examples.
4. Role permissions and approval separation are specified.
5. Reconciliation and period-close procedures are documented.
6. Staging tests cover successful payment, failed payment, duplicate payment, full/partial refund, commission hold, payout failure and membership rejection.
7. The owner separately approves any Production migration or deployment.

**Current status:** Decision register and proposed COA drafted for review. No Production database, live payment configuration, seller balance, or accounting record has been changed.
