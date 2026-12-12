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


## Owner-supplied evidence received — default ACL export

File received: `Supabase Snippet Untitled query (16).csv`  
Rows: 6. The export contains default ACL entries for two object creators (`postgres`, `supabase_admin`) in schema `public`, across three object types:

| Creator | Object type | Meaning | ACL entries reported |
|---|---|---|---|
| postgres | S | Sequences | postgres, anon, authenticated, service_role: `rwU` |
| postgres | f | Functions | postgres, anon, authenticated, service_role: `X` |
| postgres | r | Tables | postgres, anon, authenticated, service_role: `arwdDxtm` |
| supabase_admin | S | Sequences | postgres, anon, authenticated, service_role: `rwU` |
| supabase_admin | f | Functions | postgres, anon, authenticated, service_role: `X` |
| supabase_admin | r | Tables | postgres, anon, authenticated, service_role: `arwdDxtm` |

The ACL letters indicate:
- Tables `arwdDxtm`: INSERT, SELECT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, plus MAINTAIN where supported by the PostgreSQL version.
- Sequences `rwU`: SELECT, UPDATE, USAGE.
- Functions `X`: EXECUTE.

### Finding and risk

Both object creators have default ACLs that automatically grant broad table privileges, all common sequence privileges, and function EXECUTE to `anon`, `authenticated`, and `service_role` for future objects created in `public`.

This is a high-priority least-privilege finding. Default ACLs affect future objects created by the named creator roles; they do not retroactively alter existing objects. The export does not by itself establish which creator role is used by every migration or runtime deployment, nor whether every newly created object is intended to be API-exposed.

### Required action before remediation

1. Confirm which role actually creates schema objects in migrations/deployments.
2. Inventory existing object ACLs separately from default ACLs.
3. Identify required RPCs and sequence-backed insert paths.
4. Prepare creator-specific, object-type-specific default-privilege changes; do not blanket-revoke without preserving intended service/admin workflows.
5. Test the proposed defaults in staging before any Production change.

**No default privileges have been changed.** This evidence is owner-supplied; it was not queried directly by the auditor.

## Status

No result is claimed until the owner supplies the CSV exports. The auditor cannot directly connect to the Supabase Production project from this repository review. No Production SQL changes, deployment, or merge to `main` were performed.
