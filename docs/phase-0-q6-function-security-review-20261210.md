# KINI007 Q6 Function Security Review — Evidence and Remediation Plan

**Date:** 2026-12-10  
**Environment:** Supabase Staging `kffnayajsohtxlmvyddc`  
**Evidence:** User-exported Q6 function inventory/definitions and Q5 policy output from the same preflight exercise.  
**Status:** Review performed; no database grants or function definitions changed.

## Executive conclusion

The earlier statement that all nine functions were equally callable was too broad. The exported Q6 data shows nine functions with different roles:

- Two admin-check helper functions are SECURITY DEFINER and have broad effective EXECUTE privileges.
- One membership-review RPC is SECURITY DEFINER and has an explicit admin check in its body, but its EXECUTE privilege is also available to anon in the metadata.
- Five trigger functions are SECURITY DEFINER or invoker functions; trigger functions cannot be called as ordinary PostgREST RPCs merely because EXECUTE is granted.
- Two additional trigger functions are invoker functions.

Therefore, **do not blanket-revoke EXECUTE on all public functions**. The correct remediation is narrow and must preserve RLS policy helper execution and trigger behavior.

## Function-by-function evidence

| Function | SECURITY DEFINER | search_path | anon EXECUTE | authenticated EXECUTE | Role / observation |
|---|---:|---|---:|---:|---|
| `is_active_admin()` | Yes | empty | Yes | Yes | RLS helper referenced by admin policies |
| `is_kini007_admin()` | Yes | public | Yes | Yes | RLS helper referenced by multiple policies |
| `kini007_review_membership_payment(uuid, boolean)` | Yes | public | Yes | Yes | RPC; body checks `is_kini007_admin()` before changing payment/membership |
| `kini007_set_affiliate_commission_updated_at()` | No | public | Yes | Yes | Trigger function |
| `kini007_sync_product_category_fields()` | No | empty | Yes | Yes | Trigger function |
| `kini007_validate_membership_insert()` | Yes | empty | No | Yes | Trigger function; enforces caller ownership and official price |
| `kini007_validate_payment_insert()` | Yes | empty | No | Yes | Trigger function; enforces caller ownership and pending membership |
| `update_product_price_timestamp()` | No | not set | Yes | Yes | Trigger function |

The Q6 workbook contains nine rows including the header, therefore eight function records are visible in the exported workbook at this location. The earlier live Q6 narration reported nine functions; reconcile the live exported Q6 CSV/workbook and the current database result before treating the total as final. The function names listed above are the eight data rows in the workbook inspected for this review.

## Important policy dependencies

The Q5 policy export confirms that:
- `is_kini007_admin()` is called by policies on `affiliate_commissions`, `kini007_membership_payments`, `kini007_memberships`, `product_categories`, `products`, `stores`, and `video_ads`.
- `is_active_admin()` is called by policies on `seller_payment_methods` and `seller_profiles`.

These helper functions must remain executable by authenticated users for RLS policy evaluation. Revoking their EXECUTE privilege from authenticated could break admin reads and writes across the marketplace.

## Risk assessment

### A. Admin helper functions

Both admin helpers are SECURITY DEFINER. `is_active_admin()` has an empty search_path and uses `public.admin_users`; this is a good hardening pattern. `is_kini007_admin()` sets search_path to `public`, so it should be changed to an empty search_path and use fully qualified references, including `auth.uid()`, after dependency and behavior tests.

The helpers return a boolean based on the current request's `auth.uid()`; broad anon EXECUTE does not itself grant admin access, because an unauthenticated request has no authenticated user identity. Nonetheless, revoke anon EXECUTE as a least-privilege measure while retaining authenticated EXECUTE for policy evaluation.

### B. Membership review RPC

`kini007_review_membership_payment(uuid, boolean)` is SECURITY DEFINER and sets search_path to `public`. Its body calls `public.is_kini007_admin()` and raises `Admin access required` before selecting or modifying membership payment rows. It locks both records, requires pending states, validates duration, and sets reviewer fields using `auth.uid()`.

This explicit authorization is important, but the function should still be hardened:
- Set an empty search_path and schema-qualify all object references, including `auth.uid()` and `make_interval()` if required by the SQL resolution strategy.
- Revoke EXECUTE from `anon`.
- Grant EXECUTE to `authenticated` only after verifying the frontend uses this RPC and testing both admin approval and non-admin denial.
- Keep the admin check inside the function; do not rely only on frontend visibility or RLS.
- Do not change the membership price/plan workflow.

### C. Trigger functions

Trigger functions are invoked by their attached triggers, not as ordinary client RPCs. Their EXECUTE ACL should not be changed as if they were public business RPC endpoints without understanding PostgreSQL trigger behavior and Supabase deployment defaults. Preserve the existing triggers and validate them with seller membership/payment/product workflows.

## Recommended narrow remediation (not yet executed)

1. Confirm the current live Q6 export contains all function rows and owners; the current workbook count differs from the earlier reported count.
2. Inspect the function owner and explicit ACL for each row using the supplemental read-only diagnostic.
3. Harden `is_kini007_admin()` and `kini007_review_membership_payment()` with empty search_path and fully qualified references.
4. Revoke anon EXECUTE from the two admin helper functions and the membership review RPC.
5. Retain authenticated EXECUTE on both admin helpers because existing RLS policies depend on them.
6. Retain authenticated EXECUTE on the membership review RPC only if the admin UI calls it; test admin approval/rejection and non-admin denial.
7. Leave trigger-function grants and trigger definitions unchanged in this remediation.
8. Test all affected policy paths and membership checkout/review before considering the permission change complete.

## Supplemental diagnostic added

`supabase/diagnostics/finance-phase0-q6-function-review.sql` provides read-only queries for function owner/ACL, policy dependencies, trigger attachments, and trigger-vs-RPC classification. Run each SELECT separately in Staging and share results after redacting any sensitive function text.

## Deployment status

No SQL permission changes or function replacements have been executed. Finance Foundation remains on hold until the supplemental metadata is reconciled and narrow remediation is tested in Staging. Production remains unchanged.


## S2 live Staging result — policy dependencies confirmed

**Observed:** S2 executed successfully and returned **19 policy rows** in the Staging SQL Editor video supplied on 2026-12-10.

The visible rows show admin-helper references across these public tables:
- `affiliate_commissions`
- `kini007_membership_payments`
- `kini007_memberships`
- `product_categories`
- `products`
- `seller_payment_methods`
- `seller_profiles`
- `stores`
- `video_ads`

The visible policy names include admin read/insert/update/delete policies for affiliate commissions, admin update/read policies for membership payments and memberships, product/category administration policies, active-admin read policies for seller payment methods and seller profiles, store management, and video-ad administration.

**Interpretation:** Both admin helper functions are part of existing RLS authorization paths. Do not revoke `authenticated` EXECUTE from either helper. The exact 19-row CSV should be retained as the definitive policy-level evidence because the video viewport truncates some `qual` and `with_check` expressions.

**Next check:** Run S3 to map each enabled public trigger to its trigger function, then S4 to distinguish trigger-only functions from callable RPCs. No database grants or function definitions were changed by S2.


## S3 live Staging result — trigger/function mapping confirmed

**Observed:** S3 executed successfully and returned **5 trigger rows** in the Staging SQL Editor video supplied on 2026-12-10.

The visible mapping confirms:
- `affiliate_commissions` → `kini007_set_affiliate_commission_updated_at()`
- `kini007_membership_payments` → `kini007_validate_payment_insert()`
- `kini007_memberships` → `kini007_validate_membership_insert()`
- `products` → `update_product_price_timestamp()`
- `products` → `kini007_sync_product_category_fields()`

The mapping shows that the membership/payment validation functions are attached to INSERT triggers, while the two product triggers maintain product metadata and the affiliate trigger maintains the commission update timestamp.

**Interpretation:** These functions are trigger entry points, not ordinary callable RPC endpoints. Do not revoke or alter their privileges/triggers as part of the RPC hardening plan without a separate PostgreSQL trigger/privilege test. Preserve all five triggers during Finance Phase 1.

**Next check:** Run S4 to classify the nine public functions by return type and identify trigger functions separately from callable RPC functions. No database grants, function definitions, or triggers were changed by S3.


## S4 live Staging result — RPC vs trigger classification confirmed

**Observed:** S4 executed successfully and returned **9 function rows** in the Staging SQL Editor video supplied on 2026-12-10.

The results classify the functions as follows:

### Ordinary callable functions (3)
- `is_active_admin()` — returns boolean; SECURITY DEFINER.
- `is_kini007_admin()` — returns boolean; SECURITY DEFINER.
- `kini007_review_membership_payment(p_payment_id uuid, p_approve boolean)` — returns void; SECURITY DEFINER.

### Trigger / event-trigger functions (6)
- `kini007_set_affiliate_commission_updated_at()` — returns trigger; not SECURITY DEFINER.
- `kini007_sync_product_category_fields()` — returns trigger; not SECURITY DEFINER.
- `kini007_validate_membership_insert()` — returns trigger; SECURITY DEFINER.
- `kini007_validate_payment_insert()` — returns trigger; SECURITY DEFINER.
- `rls_auto_enable()` — returns event_trigger; SECURITY DEFINER.
- `update_product_price_timestamp()` — returns trigger; not SECURITY DEFINER.

The S4 result shows `is_trigger_function = false` for the three ordinary functions and `true` for the five row-trigger functions. `rls_auto_enable` is separately identified by return type `event_trigger`, so the boolean flag is false even though it is not an ordinary RPC endpoint.

## Updated Q6 decision

The S1–S4 supplemental checks are now complete based on the user-shared Staging results.

- Keep authenticated EXECUTE on `is_active_admin()` and `is_kini007_admin()` because RLS policies depend on them.
- Review/restrict anon EXECUTE on the three ordinary functions, with special attention to the membership review RPC. Confirm exact frontend/admin usage before finalizing grants.
- Do not treat trigger and event-trigger functions as ordinary RPC endpoints. Preserve their triggers and event-trigger behavior; do not change their grants without a targeted PostgreSQL/Supabase test.
- Harden `is_kini007_admin()` and `kini007_review_membership_payment()` search_path only after testing the replacement definitions and all dependent policies/workflows.
- The Q6 count is now reconciled: 9 functions total = 3 ordinary callable functions + 5 row-trigger functions + 1 event-trigger function.

No database permissions, function definitions, triggers, or event triggers were changed by S4.


## Admin frontend cross-check — membership review RPC dependency

**Source inspected:** `membership-admin.js` on the repository default branch.

The frontend:
1. Requires an authenticated Supabase session.
2. Checks the current user's `admin_users` row and requires `is_active = true` before rendering the admin review screen.
3. Loads membership payment rows.
4. Calls `db.rpc('kini007_review_membership_payment', { p_payment_id, p_approve })` when an admin approves or rejects a payment.

**Security conclusion:** The membership review RPC is actively used by the Admin UI. Preserve `authenticated EXECUTE` for this exact function. The database function must retain its own server-side admin authorization; the frontend `admin_users` check is not a substitute.

The frontend source alone does not establish the full RPC body, function search_path safety, or all role dependencies. The read-only S5 diagnostic remains required before writing a replacement function definition or a final grant migration.

**No source code, SQL function, or database permission was modified by this cross-check.**


## S5 live Staging result — metadata returned; full definitions still pending

**Observed:** The S5 read-only query executed successfully and returned **3 rows**, one for each callable function.

Visible metadata in the result grid:
- All three functions are owned by `postgres`.
- All three have `SECURITY DEFINER = true`.
- `is_active_admin()` has `search_path=""` (empty).
- `is_kini007_admin()` has `search_path=public`.
- `kini007_review_membership_payment(p_payment_id uuid, p_approve boolean)` has `search_path=public`.

The `function_definition` column is present but visibly truncated in the result grid. Therefore the full function bodies have **not yet been reviewed** and no replacement function SQL or permission migration should be finalized from this screenshot alone.

**Next evidence required:** Export the S5 result as CSV from the Supabase Results panel and share that CSV, or copy each full `function_definition` value individually. Review the full bodies before preparing any function replacement.

No database definitions, grants, or permissions were changed by S5.


## Draft remediation migration prepared — not approved for execution

Created `supabase/migrations/20261211000100_harden_admin_membership_functions.sql` on `feature/finance-foundation-hardening`.

The draft:
- Keeps authenticated EXECUTE on both admin helper functions because 19 RLS policies depend on them.
- Keeps authenticated EXECUTE on the membership review RPC because `membership-admin.js` calls it.
- Changes `is_kini007_admin()` and `kini007_review_membership_payment()` to an empty search_path, preserving their observed business logic.
- Revokes PUBLIC and anon EXECUTE from the three callable functions.
- Does not alter membership plans, prices, duration rules, tables, triggers, or production.

**HOLD:** Do not execute this migration yet. The S2 CSV with each policy's `roles`, `cmd`, `qual`, and `with_check` has not been inspected. Confirm no anon-targeted policy requires execution of either helper before finalizing the anon revokes. Also perform a syntax/test run against a disposable Staging clone or verified rollback-ready Staging backup before applying.

No database changes have been made.


## PR #32 full-file review reconciliation — 2026-12-10

The current branch comparison against `main` contains 18 added files (38 commits; 0 deletions). All 18 files were reopened for this review. The earlier Q6 narrative contained a stale count inconsistency: one section described eight function rows, while the live S1/S4 checks report nine public function objects. The live S1/S4 classification is the current evidence:
- 2 admin helper functions;
- 1 membership review RPC;
- 5 row-trigger functions;
- 1 event-trigger function (`rls_auto_enable`).
Total: 9.

### PR review findings — blockers before staging execution

1. **Do not use the standalone draft + hardening files and the staging bundle together.** The staging bundle is a combined single-transaction copy of the finance foundation and finance hardening logic. Applying the bundle after either standalone migration would replay overlapping DDL. Select exactly one reviewed execution path after tests; do not run all three.
2. **The finance foundation is not yet an operational accounting product.** No legal entity, chart of accounts, periods, opening balances, finance UI, membership/affiliate source-event adapters, or reconciliation workflows are seeded or integrated. This is intentional; do not invent these values.
3. **Posting control:** the bundle's journal-header trigger validates that the `posted_by` UUID has an active accountant/finance_manager/super_admin role. The posting RPC also validates the role. However, `p_posted_by` is still an input parameter, so its integrity depends on the service-role key being server-only and the server deriving the actor from a verified session. Never expose or accept this UUID as a trusted browser assertion.
4. **FX policy documentation needs alignment.** The bundle correctly defines `fx_rate` as functional-currency units per transaction-currency unit and enforces rounded line conversion plus functional-currency journal balance. The architecture document still contains wording that can be read as requiring every mixed-currency transaction currency to balance independently. Clarify the policy: each line retains its original transaction amount, but the journal balances in the entity's functional currency; FX conversion and rounding are validated per line.
5. **Smoke test is only a rollback test.** It requires at least one Auth user and a temporary finance posting role, then tests balanced posting, source-event state, posted immutability, exact reversal, and duplicate-reversal protection. It does not test concurrent posting, RLS behavior for real client roles, unauthorized actor spoofing through a service endpoint, or backup/restore.
6. **Admin function migration remains separate.** `20261211000100_harden_admin_membership_functions.sql` is not included in the finance staging bundle. It must be reviewed/applied as a separate, later security change only after S2 policy roles are confirmed and the admin/membership regression tests are designed. The current S2 result shows a public `stores` policy requires anon execution of `is_kini007_admin()`; the migration explicitly grants anon back to that helper. Preserve authenticated EXECUTE on both helpers and on the membership-review RPC.
7. **Q6 historical export mismatch:** the older repository blueprint and Q6 workbook disagree with the latest live nine-function result. Use the latest live S1–S5 outputs as the current snapshot, but retain the older mismatch as historical context. Re-run one same-session Q6 export before any final grant change.
8. **Staging readiness:** the Supabase project was shown as Healthy but its dashboard reported no backups and no migrations; it was a schema-only restore. It is not a verified disposable restore with a tested recovery path. No migration is approved to run until a backup/restore checkpoint exists.

### Review decision

**PR #32 remains Draft / NOT READY FOR MERGE or execution.** The finance SQL is a useful isolated foundation draft, but static review is not PostgreSQL execution validation. Required next steps: align FX documentation, choose one migration path, validate the exact SQL against a disposable restored staging database, run smoke and authorization tests, and separately approve the admin-function hardening migration. No Staging or Production database changes were made by this review.
