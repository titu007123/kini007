# KINI007 Production Security Remediation Plan

**Status:** Preparation only — not executed  
**Target branch:** `release/production-preparation`  
**Scope:** Public-schema table privileges, default privileges, function execution, RLS policy alignment, and post-change verification.

## 1. Executive summary

The read-only inspection exports supplied during the KINI007 production-preparation review indicate excessive privileges for the `anon` role on 11 application tables and permissive default privileges for objects created by `postgres` and `supabase_admin`.

The exports also indicate:
- RLS is enabled on the seven inspected core tables.
- No direct `PUBLIC` table grants were reported for the 11 inspected tables.
- The `anon`, `authenticated`, and `service_role` roles have `USAGE` but not `CREATE` on the `public` schema.
- Membership insert/payment insert validation triggers and a payment-review function were found.
- Public product read access is defined for `anon`; a separate active-product read policy for ordinary `authenticated` customers was not found in the supplied policy export.
- Function EXECUTE grants and default privileges require least-privilege review.

These findings are based on exported query results, not a direct database connection. The audit does not prove that every operation is exploitable; RLS, constraints, function checks, ownership, and API exposure also affect effective access.

## 2. Non-negotiable change controls

1. Do not execute remediation SQL against Production during preparation.
2. Do not blanket-revoke privileges from all roles or all tables.
3. Preserve public catalogue reads for logged-out visitors where intended.
4. Preserve seller, admin, payment, and service workflows only after their required access paths are documented.
5. Treat `service_role` as a privileged server-side secret role; never expose its key in browser code.
6. Apply changes only through an approved migration, with a verified backup/restore path and explicit owner approval.
7. After any approved change, verify both allowed and denied access paths using controlled test identities in a non-production environment first.

## 3. Scope and objects

Core tables inspected:
- `products`
- `product_categories`
- `affiliate_clicks`
- `affiliate_commissions`
- `admin_users`
- `stores`
- `seller_profiles`
- `kini007_memberships`
- `kini007_membership_payments`
- `kini007_membership_prices`
- `seller_payment_methods`

Owners reported in default-privilege results:
- `postgres`
- `supabase_admin`

## 4. Remediation workstreams

### A. Current table privileges

Prepare a per-table, per-role target matrix before writing any GRANT/REVOKE migration.

Expected design principles:
- `anon`: only the minimum public read access required for the public catalogue. No write, truncate, trigger, maintain, or reference privileges unless a documented feature proves a requirement.
- `authenticated`: minimum required privileges for customer, seller, and admin flows, with RLS policies providing row-level restrictions. Do not infer that a table-wide grant authorizes every row.
- `service_role`: server-side only; grant only what backend jobs and trusted server workflows need.
- Sensitive tables such as admin users, seller payment methods, membership payments, and commissions must not receive broad anonymous access.

Before changing grants, inspect table ownership, explicit ACLs, inherited privileges, API exposure, and every relevant RLS policy. The supplied ACL export identifies `postgres` as grantor for displayed direct grants, but default ACLs and inherited permissions must be assessed independently.

### B. Default privileges

Review default ACLs separately for each object-creating owner and schema:
- `postgres`
- `supabase_admin`

Prepare owner-specific default-privilege changes only after confirming which role actually creates migrations and runtime objects. Default privileges are creator-specific; changing one owner does not change another owner's defaults.

Target principles:
- New tables must not automatically grant broad write or administrative privileges to `anon`.
- New functions must not automatically grant EXECUTE to `anon` unless explicitly required.
- Sequence privileges must be limited to roles and workflows that need them.
- Reconcile existing objects separately; changing default privileges does not retroactively change existing grants.

### C. Function execution and SECURITY DEFINER

Review at minimum:
- `kini007_review_membership_payment`
- `is_kini007_admin`
- membership/payment validation functions

For every SECURITY DEFINER function:
- Confirm the owner and intended callers.
- Use a hardened, explicit search path and schema-qualify referenced objects.
- Revoke unnecessary EXECUTE grants from `anon` and `PUBLIC` where safe.
- Keep only the intended authenticated/admin or trusted server caller path.
- Confirm authorization checks are enforced inside the function, not only in the UI.
- Verify function overloads/signatures before generating exact GRANT/REVOKE statements.

Do not revoke EXECUTE from a function until its callers and dependent triggers/RPC usage are known. Trigger invocation does not require a caller to have direct EXECUTE privilege on the trigger function.

### D. RLS and marketplace behavior

Preserve existing seller membership restrictions and admin controls. Resolve the potential customer-browsing gap deliberately:
- Confirm whether logged-in customers should see the same active public catalogue as `anon`.
- If yes, prepare a narrowly scoped authenticated SELECT policy for active products.
- Keep seller private-row access and admin access separate.
- Confirm policy permissive/restrictive composition; do not add a policy without evaluating all policies on the table.

### E. Membership payment integrity

Review the payment approval function and surrounding workflow:
- Validate submitted amount and currency against the authoritative membership price or a documented exchange-rate snapshot.
- Confirm payment reference uniqueness/idempotency where applicable.
- Preserve row locking and pending-state checks.
- Confirm approval/rejection and membership activation occur atomically.
- Confirm reviewer identity is derived from the authenticated admin context.
- Review refund/reversal behavior separately.

No payment or membership data should be modified as part of this preparation document.

## 5. Required evidence before drafting executable migration SQL

Collect and retain:
1. Full table ACLs for all 11 tables, including owner and grantor.
2. Default ACLs for each object owner and object type.
3. Function signatures, owners, SECURITY DEFINER status, configuration, and ACLs.
4. All RLS policies on the 11 tables, not only the seven initially inspected.
5. Foreign keys, triggers, and dependent functions relevant to seller, membership, payment, commission, and payout workflows.
6. Frontend and backend call sites for each table/RPC.
7. Confirmed backup and restore evidence, plus explicit owner approval.

## 6. Implementation sequence after approval

1. Reconcile the live schema and migration history.
2. Confirm backup and restore readiness.
3. Finalize the per-table privilege matrix.
4. Finalize owner-specific default ACL changes.
5. Finalize function EXECUTE and SECURITY DEFINER hardening.
6. Finalize any required customer catalogue policy.
7. Build a migration with preconditions and explicit rollback steps.
8. Review and approve the migration.
9. Apply first in a staging/non-production environment.
10. Verify permitted and denied paths, including public browsing, seller CRUD boundaries, admin review, payment approval, and server-side jobs.
11. Only after separate explicit approval, schedule Production execution.

## 7. Rollback requirements

The migration must record the exact prior ACL/default-ACL/function configuration and provide corresponding restoration statements. Do not use generic blanket GRANTs as rollback. If a change affects API access, restore only the exact prior privileges and re-verify RLS and application behavior.

## 8. Current decision

**Production security remediation is not yet authorized or executed.** The next safe step is evidence reconciliation and approval of the target access matrix. No Production SQL, GRANT, REVOKE, deployment, merge to `main`, or live data change is included in this plan.
