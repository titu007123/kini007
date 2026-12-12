# KINI007 Financial Policy & Accounting Rules — Version 1.0

**Document status:** Policy draft for owner review  
**Version:** 1.0  
**Repository branch:** `release/production-preparation`  
**Document path:** `docs/KINI007_FINANCIAL_POLICY_ACCOUNTING_RULES_V1.0.md`  
**Scope:** Commercial financial rules and accounting-system requirements for KINI007  
**Implementation status:** The rules below record decisions previously specified by the owner. They do not certify that the corresponding software, payment integrations, ledgers, or database controls are implemented or operational.

---

## 1. Purpose

This document establishes the currently defined financial rules for KINI007's affiliate and marketplace operations. It separates confirmed business rules from proposed system capabilities and unresolved accounting decisions.

The policy is intended to guide future application development, accounting design, reconciliation, and operational procedures. It is not an authorization to change the Production database or payment configuration.

## 2. Business and revenue model

1. KINI007 operates an affiliate/marketplace model.
2. The platform collects customer payments centrally where the applicable checkout/payment arrangement supports it, then settles the seller's payable amount according to the approved settlement process.
3. The platform earns commission on product transactions.
4. Membership fees are a separate revenue stream from product-sale commissions.
5. The platform's gateway fee is borne by KINI007, not deducted from the seller's payout under the currently specified rule.

**Control requirement:** Product-sale income, platform commission, seller payable, gateway charges, membership income, refunds, and payout movements must be distinguishable in the accounting records. The exact journal-entry design remains to be approved.

## 3. Product commission policy

| Rule | Version 1.0 policy |
|---|---|
| Commission rate | 10% |
| Commission basis | Product |
| Gateway fee | Borne by KINI007 |
| Seller payout frequency | Weekly |
| Hold period | 7 days |
| Refund treatment | Reverse the related commission |

### 3.1 Commission lifecycle

The application/accounting workflow is expected to distinguish these states:

- **Pending:** Commission recorded but not yet approved for payout.
- **Approved:** Commission accepted as payable, subject to the hold and payout rules.
- **Paid:** Seller settlement has been completed and recorded.

A refund must reverse the commission associated with the refunded transaction. The system should retain the original transaction and commission history and record the reversal as a traceable adjustment rather than silently erasing the original financial record.

### 3.2 Items not yet defined

The owner has not yet specified in this policy:
- Whether the 10% is calculated on item price alone or includes/excludes shipping, discounts, and tax.
- The exact event that starts the 7-day hold (for example, order confirmation, delivery, or another verified event).
- Treatment of partial refunds, cancellations before dispatch, chargebacks, disputes, and negative seller balances.
- The weekly payout day, cut-off time, minimum payout threshold, and failed-payout procedure.
- Whether commission rounding is performed per item, order, or settlement batch.

These items must be decided before the rules are encoded as final payout logic.

## 4. Membership plans and revenue

The membership plan durations specified for KINI007 are:

- Monthly
- Quarterly
- Six-monthly
- Yearly

Membership pricing is intended to use World Bank income classifications as a basis for country-level pricing. The actual country-to-price mapping, price amounts, effective dates, and update procedure must be maintained as an approved pricing schedule.

Membership payments are subject to verification before a membership is treated as approved/active. The application workflow has been designed around pending membership and payment records followed by an administrative review; this document does not certify that the complete workflow is deployed or fully tested.

**Accounting separation:** Membership revenue must be recorded separately from product-sale commission. Whether membership fees are recognized immediately or over the membership period remains an open accounting-policy decision.

## 5. Currency and checkout policy

1. KINI007 intends to display prices in BDT and USD.
2. The owner specified that USD-denominated display values are to be converted to BDT using a live USD-to-BDT exchange rate.
3. Checkout/collection is intended to occur in BDT; USD is not intended to be directly collected at checkout under the current rule.

### Controls still requiring approval

The following must be specified before implementation is treated as financially complete:
- Authoritative exchange-rate provider/source.
- Rate retrieval frequency and the exact rate snapshot used for each checkout.
- Whether the rate is locked at cart, order creation, or payment initiation.
- Rounding precision and treatment of rate changes or unavailable rate feeds.
- Whether historical transactions retain their original BDT amount and exchange-rate snapshot.

The system should preserve the actual BDT amount charged and the exchange-rate evidence used for the transaction. A live display rate alone is not sufficient audit evidence.

## 6. Payment channels and bank details

Payment channels discussed for the business include:
- Visa/Mastercard
- bKash Merchant QR for manual membership-payment submission/verification
- Payoneer

PayPal was subsequently excluded from the discussed payment plan.

These are recorded as planned/discussed channels, not as confirmation that merchant accounts, gateway contracts, API integrations, or live transactions are active.

The owner also requested five bank-account input slots for recording payment/settlement bank details. The purpose, account ownership, permitted currencies, access restrictions, verification procedure, and whether all five slots are required remain to be finalized.

**Security requirement:** Bank account numbers, payment references, identity documents, and other sensitive financial data must not be exposed through public pages or unrestricted client-side access. Access must be limited to authorized operational roles.

## 7. Accounts & Finance module requirements

The proposed KINI007 navigation/module includes:

1. Chart of Accounts
2. Income Ledger
3. Expense Ledger
4. Account Head Report
5. Financial Summary

The module is intended to support visibility into platform income, expenses, commission balances, membership receipts, gateway fees, and seller settlements.

The module list is a recorded requirement. It does not establish that each screen, report, ledger posting, or underlying database control is implemented.

## 8. Minimum accounting records and audit trail

The system should be designed to preserve, at minimum, the following transaction evidence where applicable:

- Unique transaction/order reference.
- Seller and buyer/order reference, subject to privacy controls.
- Gross product amount and currency.
- Discount, shipping, and tax components where applicable.
- Commission rate and commission amount.
- Gateway fee and the party bearing that fee.
- Refund/adjustment amount and reference to the original transaction.
- Membership plan, price, currency, payment reference, and review status.
- BDT amount charged and the exchange-rate snapshot used, where conversion applies.
- Seller payout batch/reference, amount, date, and final status.
- Actor, timestamp, and reason for manual approval or financial adjustment.

Financial history should be traceable. Paid commissions and completed payouts should not be silently deleted; corrections should use documented reversals or adjustment entries.

## 9. Accounting controls to be designed

The following controls are required design considerations, but their implementation has not been verified:

- Role-restricted access to financial records and bank details.
- Separation between payment submission and payment approval.
- Recorded administrator identity, timestamp, and reason for approval/rejection.
- Reconciliation of gateway receipts against orders and bank settlement.
- Reconciliation of seller payout batches against bank/payment-provider evidence.
- Reconciliation of membership payment submissions against actual receipts.
- Controlled handling of refunds, reversals, chargebacks, and failed payouts.
- Immutable or auditable records for completed financial events.
- Periodic review of pending, approved, overdue, and paid commission balances.

## 10. Pending decisions before final accounting implementation

The owner/accounting reviewer must approve the following before this policy can be considered complete for implementation:

| Area | Decision required |
|---|---|
| Commission base | Treatment of shipping, discounts, taxes, and item-level rounding |
| Hold period | Exact event from which the 7-day period is counted |
| Weekly payout | Payout day, cut-off, minimum amount, and failed-payout handling |
| Refunds | Partial refunds, cancellations, chargebacks, and negative balances |
| FX | Authoritative live-rate source, snapshot timing, precision, and fallback |
| Membership revenue | Recognition timing and treatment of unused/refunded membership |
| Manual payment review | Required evidence, reviewer authority, and rejection/refund process |
| Bank accounts | Purpose and access rules for the five requested account slots |
| Accounting method | Approval of double-entry bookkeeping and accounting basis |
| Tax/compliance | Applicable tax treatment, invoices/receipts, and statutory reporting requirements |
| Reconciliation | Frequency, responsible role, and sign-off procedure |
| Period close | Monthly close process, correction controls, and report retention |

No tax rate, legal obligation, accounting standard, or journal-entry treatment is assumed by this version.

## 11. Implementation and approval status

**Defined by owner and recorded in Version 1.0:**
- 10% product commission.
- Platform bears gateway fees.
- Weekly seller payout cadence.
- 7-day hold period.
- Commission reversal when the related sale is refunded.
- Monthly, quarterly, six-monthly, and yearly membership durations.
- World Bank income classification as the intended basis for membership pricing.
- BDT and USD display with BDT checkout/collection using a live USD-to-BDT rate for conversion.
- Proposed Accounts & Finance module and five bank-account input slots.

**Not confirmed as implemented or operational:**
- Complete double-entry accounting.
- Chart of Accounts and fully functioning income/expense ledgers.
- Automated gateway integrations and live payment collection.
- Automated FX rate capture and transaction-level rate snapshots.
- Weekly seller payout automation and reconciliation.
- Complete refund/chargeback accounting.
- Tax and statutory accounting treatment.
- Full audit-trail and period-close controls.

This is a preparation document. It does not authorize Production SQL execution, deployment, merging to `main`, or changes to live payment settings. Such actions require separate review, testing, and explicit owner approval.

---

**End of document — KINI007 Financial Policy & Accounting Rules, Version 1.0**
