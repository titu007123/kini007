# KINI007 Production Column-Level Privilege Audit — Evidence Pending

**Branch:** `release/production-preparation`  
**Status:** Audit procedure prepared; Supabase result not yet supplied.  
**Change control:** Read-only SQL only. No Production grants or data changed.

## Objective

Determine whether `anon`, `authenticated`, or `service_role` has column-level privileges on public tables, then compare sensitive columns with application workflows and table-level ACLs.

## Why this is the next gate

The existing owner-supplied effective table privilege export reports broad table-level privileges for the client/API roles across all 15 public tables. Column-level grants can add permissions beyond table-level ACLs, but their absence would not cancel broad table-level privileges. This audit is therefore an additional layer, not a substitute for table ACL and RLS review.

## Read-only queries

Run the SQL in `docs/PRODUCTION_COLUMN_PRIVILEGE_AUDIT_READONLY.sql` in Supabase SQL Editor. Export both result sets:
1. Column-level grants for `anon`, `authenticated`, and `service_role`.
2. Column inventory for the six sensitive tables: `admin_users`, `seller_profiles`, `seller_payment_methods`, `kini007_membership_payments`, `kini007_memberships`, and `affiliate_commissions`.

The second result is necessary because information_schema.column_privileges may return no rows when access comes entirely from table-level grants. A zero-row column-grant result does not mean the roles have no column access.

## Interpretation guardrails

- Do not infer exposure of a particular column from table-level grants alone; combine column ACLs, table ACLs, RLS policies, views, and application queries.
- RLS is row-level, not a substitute for column minimization. Consider restricted views or server-side functions for highly sensitive fields when the application requires only a subset of a row.
- Never revoke grants until the application call-site inventory is reconciled and a non-production test plan exists.
- Keep service-role credentials server-side; service_role bypasses RLS and should not be used in browser clients.

## Evidence status

Pending owner execution and upload of both CSV exports. The auditor cannot directly connect to the user's Supabase Production project from this repository review. No result is claimed yet.

## Next decision

After receiving both exports, classify each column as public, seller-owned, admin-only, financial, identity-sensitive, or internal; compare actual grants with application call sites; then draft a narrow, reversible remediation plan. Do not run remediation in Production as part of this audit.
