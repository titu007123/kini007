# KINI007 Finance Phase 1 — Staging Review Checklist

**Status:** Draft implementation package. Not deployed.  
**Branch:** `feature/enterprise-finance-foundation`

## Files
- `supabase/migrations/20261204000100_finance_foundation_draft.sql` — additive finance foundation draft.
- `supabase/tests/finance-foundation-smoke-test.sql` — rollback-only staging smoke test.
- `supabase/diagnostics/finance-phase0-preflight.sql` — read-only Phase 0 live metadata queries.
- `docs/phase-0-final-gate-review.md` — evidence-based Phase 0 gate report.
- `docs/enterprise-finance-database-blueprint-v1.md` — target architecture and migration blueprint.

## Included in the Phase 1 draft
- Separate `finance` schema.
- Currency reference table (BDT and USD seeded only if absent).
- Legal entity configuration (no legal entity row is invented or seeded).
- Chart of accounts with same-entity hierarchy.
- Accounting periods.
- Idempotent source event registry.
- Journal headers and journal lines.
- Append-only audit log.
- Finance user-role registry.
- Draft-only line editing, posted journal immutability, and a server-side journal posting function.
- RLS enabled and forced; no browser role receives finance table access.

## Important review notes before staging execution
1. The SQL file is a draft and has not been executed or tested against the live Supabase version.
2. Review Postgres syntax and Supabase role behavior in a disposable restored staging project.
3. Confirm the finance schema is not exposed through PostgREST; the migration intentionally grants no schema usage to anon/authenticated.
4. Review ownership of the schema and SECURITY DEFINER functions. The posting function accepts an actor UUID because trusted server code must authenticate and authorize the real finance operator before calling it. Never accept an arbitrary actor UUID from the browser.
5. Confirm the project service role's BYPASSRLS and schema privileges; keep service-role credentials server-side only.
6. Review the accounting period and reversal policies with an accountant.
7. The current migration intentionally does not seed a legal entity, account heads, memberships, affiliate journals, seller payouts, gateway settings, or payment credentials.
8. Before any production execution, confirm a tested backup/restore and obtain an explicit deployment approval.

## Smoke test
Run `supabase/tests/finance-foundation-smoke-test.sql` only after applying the migration to a disposable staging database. It tests:
- Balanced journal posting.
- Source event status transition.
- Posted journal immutability.
- Exact reversal posting.
- Duplicate reversal protection.

The script ends with ROLLBACK so test records are not retained.

## Known scope limits
- No production RLS policies for human finance roles yet; access is service-side only in this foundation.
- No user-facing UI or reports yet.
- No payment provider adapter, credential vault, signed webhook, or settlement reconciliation yet.
- No membership or affiliate source integration yet.
- No order, seller payable, 10% commission calculation, payout, or refund integration yet; the repository evidence does not currently establish these workflows.
- No automatic account-code or journal-number allocation UI yet.
