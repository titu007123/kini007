# KINI007 Finance Phase 1 — Staging Handoff

**Branch:** `feature/finance-foundation-hardening`  
**Status:** PostgreSQL 17 CI validated; actual Supabase Staging execution remains on hold.

## What has been prepared
- Finance architecture and additive migration draft are on this feature branch.
- A trailing comma syntax defect in `finance.journal_lines` was corrected in commit `75e5ac786dc7d46e849fc6af18464ef2b488c846`.
- A final database readiness report records unresolved metadata and business workflow gates.
- A rollback-only smoke test is available for a disposable staging database.
- Isolated GitHub Actions PostgreSQL 17 validation passed on commit `6ae00d97ff510bfbd18965ef7f508d70f4046a64` (run `48620413042`).
- The CI run applied the combined staging bundle, passed all transactional smoke-test assertions, and passed schema/security invariants: nine finance tables, forced RLS, no finance schema USAGE or function EXECUTE for browser roles, no direct UPDATE on journals/journal lines, no UPDATE/DELETE on audit log, and the service-role posting RPC grant.
- The CI test database used minimal Supabase-compatible roles and an `auth.users` stub. This is PostgreSQL 17 validation, not a full Supabase Staging integration test.

## What has NOT happened
- No Supabase staging project has been created by this work.
- No production or staging database has been connected to or modified.
- No backup has been created or restored by this work.
- No migration has been run in the actual Supabase Staging project or Production.
- No real Supabase Auth/RLS/PostgREST integration test has been completed.
- No backup/restore drill has been performed by this work.
- No gateway credentials or live payment integration have been configured.

## Owner actions required before any SQL execution

1. In Supabase, create a separate disposable staging project. Do not use the production project.
2. Take a production backup using Supabase's supported backup/export process and restore it into staging. If a full restore is unavailable on the current plan, use an approved schema-and-sanitized-data staging copy; do not copy real customer secrets or payment credentials.
3. Confirm that staging has the expected extensions and roles, including `pgcrypto`, `auth.users`, and Supabase roles used by the migration.
4. Re-run the read-only metadata preflight against one consistent staging snapshot. Export Q1–Q8 with headers and retain row counts. Re-run Q10 as a single complete statement and export the full result.
5. Confirm the business assumptions in `docs/final-database-readiness-review-20261205.md`, especially that KINI007 currently does not hold independent sellers' product-sale funds and that no verified order/payout source workflow has yet been identified.
6. Only after these checks, review the migration SQL and execute it in staging under an authorized database owner. Do not paste service-role keys or database passwords into chat, GitHub, browser JavaScript, or SQL files.
7. Run `supabase/tests/finance-foundation-smoke-test.sql` in staging only after migration review and approval. It ends with `ROLLBACK`; inspect the SQL output and confirm all expected PASS notices.
8. Before exposing the posting RPC through any backend, ensure the backend derives `p_posted_by` from a verified authenticated session. Never accept a browser-supplied actor UUID as proof of identity; keep the Supabase service-role key server-side only.
9. Test authorization, RLS behavior, posting, reversal, duplicate source-event handling, concurrent posting, and backup/restore before requesting production approval.

## Execution order in staging

1. Confirm and document the staging project ref and backup/restore evidence (project ref only; never share secrets).
2. Review the full migration and test SQL.
3. Apply the migration once in staging.
4. Run the smoke test.
5. Run read-only checks for created finance objects, RLS flags, grants, function settings and triggers.
6. Record results and remediate any failures.
7. Obtain explicit owner approval before planning a production change window.

## Important boundaries
- Preserve Starter, Growth and Business plans and monthly, quarterly, half_yearly and yearly periods.
- Do not change `kini007_membership_prices`.
- Preserve the 10% seller commission commercial rule, but do not create commission journals from product rows; a verified order/commission source workflow is still required.
- Do not enable seller payable/payout accounting while the public policy says customers pay independent sellers directly and KINI007 does not hold those funds.
- Do not add live payment gateway credentials to this foundation migration. Provider adapters, signed webhooks and settlement reconciliation are separate later work.

## Current gate
**PostgreSQL 17 isolated CI: PASS. Actual Supabase Staging: NOT RUN.** Waiting for a disposable Supabase staging project and verified backup/restore path, followed by owner-approved Staging execution. Production remains unchanged.
