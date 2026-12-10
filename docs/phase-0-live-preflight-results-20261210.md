# KINI007 Finance Phase 0 — Live Staging Preflight Results

**Date:** 2026-12-10  
**Project:** Supabase Staging `kffnayajsohtxlmvyddc`  
**Branch reviewed:** `feature/finance-foundation-hardening`  
**Execution scope:** Read-only metadata SELECT queries Q1–Q10 in Supabase SQL Editor. No schema or data changes were made by these queries.

## Executive decision

**Phase 0 metadata collection is substantially complete. Phase 1 migration execution remains on HOLD.**

The live preflight resolves two earlier metadata uncertainties: the current public schema has RLS enabled on all 16 reported public tables, and `products` has a primary key plus its expected foreign keys and indexes. It also confirms that the current schema does not expose separate order, seller-payout, or refund base tables under the searched names.

The principal unresolved security item is Q6: the metadata query reported 9 public functions, 7 marked SECURITY DEFINER, and both `anon_can_execute` and `authenticated_can_execute` true for the returned functions. This must be reviewed function-by-function before any permission changes. Do not blanket-revoke EXECUTE because existing RLS policies may depend on helper functions.

## Results by query

| Query | Result observed | Interpretation |
|---|---|---|
| Q1 — Public objects and RLS flags | 16 public tables; all 16 `rls_enabled = true`; all 16 `rls_forced = false` | RLS is enabled, but not forced for table owners. |
| Q2 — Public columns | 154 column rows | Column metadata is now available, including seller/payment-related tables omitted from the earlier export. |
| Q3 — Constraints | 47 constraints | Includes primary/foreign/unique/check constraints returned by the query. |
| Q4 — Indexes | 32 indexes | Current live index inventory; do not remove or rename indexes as part of Finance Phase 1. |
| Q5 — RLS policies | 42 policies | Existing marketplace and membership policies must be preserved pending a dependency review. |
| Q6 — Functions and EXECUTE privileges | 9 public functions; 7 SECURITY DEFINER; query output showed anon and authenticated EXECUTE true for all returned rows | High-priority review item. Inspect each definition, owner, search_path and policy dependency before changing grants. |
| Q7 — Non-internal triggers | 5 enabled triggers | Includes membership/payment validation, product price timestamp, product category sync, and affiliate commission timestamp behavior. |
| Q8 — Candidate commerce tables | 3 matches: `kini007_membership_payments`, `seller_payment_methods`, `seller_profiles` | No separate `orders`, `payouts`, or `refunds` base table was returned by the name search. This does not prove no workflow exists elsewhere (e.g. external systems or differently named objects). |
| Q9 — Products constraints and indexes | 3 constraints: `products_pkey`, `products_category_id_fkey`, `products_seller_id_fkey`; 6 indexes | Earlier concern that Products lacked a primary key/index is resolved for this Staging snapshot. |
| Q10 — Operational status counts | `Success. No rows returned` | Consistent with the known schema-only Staging restore: tables exist but operational rows were not copied. It does not indicate a query failure. |

## Security findings and required actions

### 1. Function EXECUTE privileges — BLOCKER

The Q6 result indicates broad EXECUTE access for `anon` and `authenticated` across the nine listed public functions. This is not, by itself, proof of an exploitable vulnerability: each function's body, authorization checks, owner, search_path, and policy usage matter.

Required before permission changes:
- Review the complete Q6 output for all nine functions.
- Classify each function as a policy helper, validation trigger function, or callable RPC.
- Verify every SECURITY DEFINER function has a safe fixed search_path and schema-qualified object references.
- Check which RLS policies invoke `is_active_admin` and `is_kini007_admin`.
- Revoke broad EXECUTE only from functions that do not require it, then explicitly grant the minimum required roles.
- Test membership review and admin workflows after any permission change.

**Do not run a blanket `REVOKE EXECUTE ON ALL FUNCTIONS` command.** That could break existing policy checks and membership functionality.

### 2. RLS is enabled but not forced

All 16 public tables have RLS enabled, but `relforcerowsecurity` is false. This is a metadata observation, not an instruction to force RLS on existing commerce tables. Any change requires a separate owner-reviewed policy and owner/bypass-role analysis.

### 3. Affiliate commission deletion

Q5 shows existing admin DELETE access/policy for affiliate commissions. This conflicts with the desired append-only financial audit model if finance postings are stored by mutating or deleting source commission records. Do not change the current workflow in this phase. The finance ledger must preserve its own posted journal immutability and use reversal/adjustment entries.

### 4. Commerce source workflow remains unverified

Q8 did not return order, payout, or refund tables. Do not create seller-payable, payout, refund, or 10% commission journal automation based only on product records. First identify and approve the actual source-of-truth event and settlement evidence.

## Corrections to earlier repository-only assumptions

- The earlier supplied export did not show all current public columns or RLS flags. The live Staging Q1/Q2 results now provide those values.
- The earlier apparent missing `products` primary key was an export omission or snapshot mismatch; Q9 confirms `products_pkey` in this Staging snapshot.
- Q10 returning no rows is expected because Staging was restored schema-only. Do not infer that production has no memberships, payments, or commissions.

## Migration readiness

| Gate | State |
|---|---|
| Read-only Q1–Q10 metadata collection | Complete, based on user-shared results |
| Products PK/FK/index verification | Passed |
| RLS table flags captured | Passed; all 16 enabled, none forced |
| Existing policies preserved | Required |
| SECURITY DEFINER and EXECUTE grant review | **Blocked** |
| Foundation + hardening SQL parsed/executed on PostgreSQL | **Not tested** |
| Rollback-only smoke test | **Not run** |
| Finance actor provisioning and authorization model | **Needs design/test** |
| Backup/restore validation evidence | **Not confirmed in this review** |
| Production approval | **Not approved** |

## Next safe work

1. Review the complete Q6 function output, especially definitions and settings; redact any secrets before sharing.
2. Prepare a narrowly scoped function-permission remediation plan that preserves RLS policy helpers and current membership/admin behavior.
3. Validate the combined Finance SQL in a disposable Staging environment and run the rollback-only smoke test only after the migration has passed syntax and privilege review.
4. Keep the migration in Draft PR #32. Do not merge, deploy, or run it in Production.

**No migration was executed as part of this preflight.**
