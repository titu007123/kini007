# KINI007 Journal Entry Rules & Double-Entry Accounting Design — Draft 1.0

**Status:** Design draft for owner and accountant review; not approved for live posting  
**Branch:** `release/production-preparation`  
**Related documents:**
- `docs/KINI007_FINANCIAL_POLICY_ACCOUNTING_RULES_V1.0.md`
- `docs/KINI007_FINANCIAL_DECISION_REGISTER_AND_COA_DRAFT_1.0.md`

> **Important limitation:** This document proposes balanced accounting patterns for review. It does not establish KINI007's accounting basis, tax treatment, revenue-recognition policy, commission base, or legal ownership of collected funds. Those decisions remain open. Do not implement these examples as live journal-posting code until an accountant and the owner approve them.

## 1. Objective and accounting convention

KINI007's proposed accounting design uses double-entry bookkeeping: every journal entry must have equal total debits and credits.

- Debit and credit are accounting sides, not synonyms for increase and decrease.
- Asset and expense accounts normally increase with a debit.
- Liability, equity and revenue accounts normally increase with a credit.
- Every posted journal entry must balance.
- A journal entry must have a unique reference, transaction date, posting date, source event, currency, preparer/system identity and audit trail.
- Posted entries must not be silently edited or deleted. Corrections should use linked reversal or adjustment entries.

The use of double-entry is a proposed design choice and still requires formal owner/accountant approval under FIN-13.

## 2. Relevant proposed accounts

Use the proposed COA codes as provisional references only:

| Code | Account | Normal balance |
|---|---|---|
| 1010–1050 | Operating Bank accounts | Debit |
| 1100 | Payment Provider Clearing | Debit |
| 1110 | Cash/Manual Collection Clearing | Debit |
| 1200 | Seller Receivable / Recoverable Balance | Debit |
| 2010 | Seller Payables — Pending | Credit |
| 2020 | Seller Payables — Approved | Credit |
| 2030 | Customer Refunds Payable | Credit |
| 2040 | Membership Deferred Revenue | Credit |
| 2050 | Tax Payable (only after tax policy approval) | Credit |
| 4010 | Product Commission Revenue | Credit |
| 4020 | Membership Revenue | Credit |
| 5010 | Commission Reversal / Refunds | Debit |
| 6010 | Payment Gateway Fees | Debit |
| 6020 | Bank and Transfer Charges | Debit |
| 6070 | FX Difference — Loss (conditional) | Debit |
| 7010 | FX Difference — Gain (conditional) | Credit |

Additional control accounts may be required after the actual payment-provider, bank and seller-funds arrangements are confirmed. Do not assume that the provisional list is a complete statutory COA.

## 3. Product transaction — central collection model

### 3.1 Variables and assumptions

For the illustration only:

- (G) = eligible product transaction amount collected for the product, excluding any components not yet defined.
- (C) = platform commission, provisionally (10\%\) of the approved commission base.
- (S) = seller payable amount, provisionally (G-C).

This illustration assumes the marketplace contract and payment arrangement permit KINI007 to collect the customer funds and recognize a seller payable. The commission base, shipping, discounts, tax, cancellations and timing of revenue recognition remain subject to FIN-01 and FIN-02.

### 3.2 At the point the sale is recognized

| Account | Debit | Credit |
|---|---:|---:|
| Payment Provider Clearing (1100) | G | — |
| Seller Payables — Pending (2010) | — | S |
| Product Commission Revenue (4010) | — | C |
| **Total** | **G** | **S + C = G** |

The 7-day hold affects payout eligibility, not the balancing identity of this illustrative entry. If the accounting recognition event differs from the collection event, a separate receivable/contract-liability design may be required.

### 3.3 When the payment provider settles funds to the bank

If the provider deducts a fee (F) from the settlement:

| Account | Debit | Credit |
|---|---:|---:|
| Operating Bank (appropriate 1010–1050) | G − F | — |
| Payment Gateway Fees (6010) | F | — |
| Payment Provider Clearing (1100) | — | G |
| **Total** | **G** | **G** |

This records the gateway fee as KINI007's expense, consistent with the owner-defined rule that the platform bears the fee. If the provider bills the fee separately, record the fee when charged instead; do not record it twice.

### 3.4 When the 7-day hold is satisfied and payable becomes eligible

If pending and approved payables are separate GL accounts:

| Account | Debit | Credit |
|---|---:|---:|
| Seller Payables — Pending (2010) | S | — |
| Seller Payables — Approved (2020) | — | S |
| **Total** | **S** | **S** |

This is a reclassification only. It does not create a second seller liability or a new expense. If the system uses one seller-payables control account with subledger statuses, no general-ledger transfer may be needed.

### 3.5 When the seller is paid

| Account | Debit | Credit |
|---|---:|---:|
| Seller Payables — Approved (2020) | S | — |
| Operating Bank (appropriate 1010–1050) | — | S |
| **Total** | **S** | **S** |

Retain payout batch ID, seller ID, bank/provider reference, amount, currency, execution date and final status.

## 4. Refunds and commission reversals

The owner-defined rule is to reverse the commission related to a refunded transaction. The exact treatment of partial refunds, seller recovery, refunds before/after payout and chargebacks is still pending FIN-05.

### 4.1 Full refund where seller payable has not yet been paid

For a full refund of the illustrative sale, assuming the original seller payable remains outstanding and the commission was recognized:

| Account | Debit | Credit |
|---|---:|---:|
| Seller Payables — Pending/Approved (2010/2020) | S | — |
| Commission Reversal / Refunds (5010) | C | — |
| Customer Refunds Payable (2030) | — | G |
| **Total** | **S + C = G** | **G** |

When the customer refund is paid:

| Account | Debit | Credit |
|---|---:|---:|
| Customer Refunds Payable (2030) | G | — |
| Operating Bank / Payment Provider Clearing | — | G |
| **Total** | **G** | **G** |

The exact debit account may differ depending on whether the original customer funds remain in provider clearing or have already settled to the bank. Link the refund to the original order and original journal entry.

### 4.2 Refund after seller payout has already occurred

If the seller has already received the amount that must be recovered, the system may need a seller receivable/recoverable balance (1200), subject to the seller agreement and applicable law. Do not create a negative seller payable or automatically debit future payouts without an approved contractual and operational rule.

The recovery entry must separately identify:
- The customer refund obligation.
- The commission reversal.
- The amount recoverable from the seller, if any.
- Any amount borne by KINI007.

This case requires an approved FIN-05 policy before automation.

### 4.3 Partial refunds

Do not assume that every partial refund causes a simple proportional commission reversal. That may be a candidate rule, but FIN-05 must define the calculation base, rounding, shipping/tax allocation and seller recovery. Store the original amount, refunded amount, commission adjustment and calculation evidence.

## 5. Membership payments

Membership payment verification and revenue recognition are separate events.

### 5.1 Receipt submitted or received but awaiting verification

Where actual funds have been received and can be reliably identified:

| Account | Debit | Credit |
|---|---:|---:|
| Bank / Cash-Manual Collection Clearing (1010–1050 / 1110) | M | — |
| Membership Payment Suspense / Unverified Receipts (proposed liability account) | — | M |
| **Total** | **M** | **M** |

The suspense account is a proposed additional liability account and should be added to the COA only after review. A screenshot or payment reference submitted by a user does not by itself prove that funds were received. If no funds have been verified, do not debit cash/bank or recognize a receipt merely because a pending payment record exists.

### 5.2 After payment verification

The debit/credit treatment depends on the approved membership revenue-recognition policy:

**Option A — Recognize immediately, only if approved and appropriate:**

| Account | Debit | Credit |
|---|---:|---:|
| Membership Payment Suspense | M | — |
| Membership Revenue (4020) | — | M |
| **Total** | **M** | **M** |

**Option B — Defer and recognize over the membership period, if accrual treatment is approved:**

| Account | Debit | Credit |
|---|---:|---:|
| Membership Payment Suspense | M | — |
| Membership Deferred Revenue (2040) | — | M |
| **Total** | **M** | **M** |

When the relevant membership service/benefit is earned, recognize the approved portion:

| Account | Debit | Credit |
|---|---:|---:|
| Membership Deferred Revenue (2040) | Recognized portion | — |
| Membership Revenue (4020) | — | Recognized portion |
| **Total** | **Equal** | **Equal** |

The owner/accountant must select the applicable method under FIN-08. Do not post both options.

### 5.3 Rejected or duplicate membership payment

If money was actually received and must be returned, recognize a refund payable and clear it when paid. If the submitted payment was never received, no cash refund entry should be fabricated. Record the review decision and evidence in the operational audit trail.

## 6. Gateway fees and bank charges

Where KINI007 is contractually responsible for a gateway fee:

| Account | Debit | Credit |
|---|---:|---:|
| Payment Gateway Fees (6010) | F | — |
| Bank / Payment Provider Clearing | — | F |
| **Total** | **F** | **F** |

Use the actual fee debit/settlement evidence. If the fee is deducted from gross settlement, use the combined settlement entry in section 3.3. Never expense the same fee twice.

Bank transfer charges may be recorded similarly to Bank and Transfer Charges (6020), based on the bank statement.

## 7. Foreign exchange and BDT collection

The current business rule specifies BDT checkout/collection and BDT/USD display using a live USD-to-BDT rate. It does not yet define the authoritative rate source, lock time, rounding, or accounting treatment.

Minimum transaction evidence:
- Display currency and displayed amount.
- USD/BDT rate and source.
- Rate timestamp and lock event.
- Final BDT amount charged.
- Provider/bank settlement currency and amount.
- Any realized difference between recorded and settled amounts.

Do not create FX gain/loss entries solely from a changing display rate. FX entries (6070/7010) require a defined accounting policy and evidence of an actual accounting exchange difference.

## 8. Journal control and posting requirements

Every journal header and line should support:

- Unique journal ID and source transaction/event ID.
- Transaction date, posting date and timezone.
- Account code and account name.
- Debit and credit amounts; one currency per journal or an explicitly designed multi-currency structure.
- Currency code and, where relevant, approved FX rate/source/timestamp.
- Seller/order/membership/payment/payout references as applicable.
- Narration and adjustment/reversal linkage.
- Created by, approved by, created timestamp and approval timestamp.
- Status: draft, pending approval, posted, reversed.
- Idempotency key to prevent duplicate posting from retries/webhooks.

Validation before posting:
1. Total debits equal total credits.
2. All account codes exist and are active.
3. Amounts are non-negative and use approved precision.
4. Source event has not already generated a posted journal.
5. Posting date is in an open accounting period.
6. Required approvals and source evidence exist.
7. Reversals reference the original posted journal and do not erase it.

## 9. Segregation of duties

- A seller/user may submit payment evidence but must not approve their own payment.
- An administrator may review only within their assigned authority.
- A payout batch should be prepared and approved under a documented process; where staffing permits, the same person should not both prepare and independently approve a material payout.
- Manual journal adjustments require a reason and an audit record.
- Access to bank details and financial ledgers must be restricted by role.
- Service credentials must remain server-side and must never be placed in browser code.

## 10. Required reconciliation reports

At a defined recurring frequency, reconcile:

1. Payment Provider Clearing to provider settlement statements.
2. Bank accounts to bank statements.
3. Seller Payables Pending/Approved to seller-level subledger totals.
4. Paid seller payouts to payout batch and bank/provider evidence.
5. Refund Payables and commission reversals to refund records.
6. Membership suspense/deferred revenue/revenue to verified payment records and membership periods.
7. Gateway and bank fees to provider/bank statements.
8. Journal totals to the trial balance.

Unmatched items must remain visible in an exception list with owner, age, reason and resolution evidence.

## 11. Unresolved approval gates

This design cannot be finalized until the owner/accountant resolves at least:

- FIN-01: exact commission base and rounding.
- FIN-02: sale/commission recognition trigger.
- FIN-03: start event for the seven-day hold.
- FIN-04: weekly payout schedule and exception handling.
- FIN-05: full/partial refunds, chargebacks and seller recovery.
- FIN-06/07: FX source, lock and snapshot policy.
- FIN-08/09: membership revenue recognition and refunds.
- FIN-10/11: manual payment review and live payment-channel status.
- FIN-12: bank-account ownership and access.
- FIN-13: accounting basis and formal approval of double-entry.
- FIN-14: tax and statutory treatment.
- FIN-15/16: reconciliation and period close.

## 12. Status and restrictions

**Prepared:** Proposed double-entry patterns for product collection, commission, seller payable, gateway fees, refunds and membership receipts.

**Not approved/implemented:** Final journal-entry policy, COA activation, live journal posting, automated reconciliation, seller payout automation, FX accounting, tax configuration and Production database changes.

This is a design artifact on the preparation branch only. It does not authorize SQL execution on Production, deployment, merging to `main`, or changing live payment settings. Any such work requires separate staging tests and explicit owner approval.

---

**End of document — KINI007 Journal Entry Rules & Double-Entry Accounting Design, Draft 1.0**
