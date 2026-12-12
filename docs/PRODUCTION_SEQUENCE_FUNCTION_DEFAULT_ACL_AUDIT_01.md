# KINI007 Production Sequence, Function and Default ACL Audit — Evidence Pending

**Branch:** `release/production-preparation`  
**Status:** Read-only audit query prepared; owner-supplied result pending.  
**Change control:** No Production privileges or functions modified.

## Purpose

Continue the least-privilege review beyond table and column ACLs by checking:
1. Sequence privileges for `anon`, `authenticated`, and `service_role`.
2. Function/procedure EXECUTE grants for those roles.
3. Function owner, SECURITY DEFINER flag, function configuration/search_path, and raw ACL.
4. Default privileges for objects created in the `public` schema.

## Execution

Run the four read-only queries in `PRODUCTION_SEQUENCE_FUNCTION_DEFAULT_ACL_READONLY.sql` in Supabase SQL Editor. Export each result separately and retain the query/result pairing.

## Interpretation

- Sequence `USAGE` and `SELECT` may be required for identity-backed inserts, but must be granted only to roles and tables that need them.
- Function EXECUTE grants require signature-specific review. Do not revoke an RPC until browser, server, SQL, and trigger callers have been mapped.
- SECURITY DEFINER functions require review of owner, authorization checks, search_path, schema qualification, and caller exposure.
- Trigger functions are invoked by triggers; application callers do not generally need direct EXECUTE grants merely for trigger firing.
- Default ACLs are creator-specific and do not retroactively change existing objects. Review each object-creating role independently.
- Supabase-managed roles and functions may require platform privileges. Do not alter managed role attributes or blanket-revoke default ACLs.

## Evidence dependency

This audit complements, but does not replace, the pending column-level privilege audit. A complete remediation matrix requires both exports plus application call-site reconciliation.

## Status

No result is claimed until the owner supplies the CSV exports. The auditor cannot directly connect to the Supabase Production project from this repository review. No Production SQL changes, deployment, or merge to `main` were performed.
