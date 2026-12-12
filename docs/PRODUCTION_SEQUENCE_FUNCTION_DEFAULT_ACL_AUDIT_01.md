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


## Owner-supplied evidence received — routine EXECUTE privileges

File received: `Supabase Snippet Untitled query (18).csv`  
Rows: 22; seven public routines are listed. Every row has `privilege_type = EXECUTE` and `is_grantable = NO`.

| Routine | anon | authenticated | service_role |
|---|---:|---:|---:|
| `is_active_admin` | Yes | Yes | Yes |
| `is_kini007_admin` | Yes | Yes | Yes |
| `kini007_review_membership_payment` | Yes | Yes | Yes |
| `kini007_set_affiliate_commission_updated_at` | Yes | Yes | Yes |
| `kini007_sync_product_category_fields` | Yes | Yes | Yes |
| `kini007_validate_membership_insert` | No | Yes | Yes |
| `kini007_validate_payment_insert` | No | Yes | Yes |
| `update_product_price_timestamp` | Yes | Yes | Yes |

### Interpretation

- The payment-review RPC has EXECUTE granted to `anon` as well as authenticated and service_role. This is a priority to inspect, but the grant alone does not prove an anonymous caller can approve/reject payments. Function body authorization, signature, SECURITY DEFINER status, and search_path determine the actual risk.
- The admin helper routines are executable by anon. If they only return a boolean about the caller, assess whether their output leaks admin membership and whether they are safely scoped to `auth.uid()`.
- The names ending in update/sync/validate suggest trigger functions, but the name alone is not proof. Trigger invocation and direct RPC exposure must be distinguished by inspecting return type, trigger dependencies, and function body. A trigger function cannot normally be called as an ordinary SQL function.
- The two validation routines are not listed for anon; they are executable by authenticated and service_role.
- No role has grant option in the supplied export.

### Next evidence required

Run query 3 in the read-only SQL file to obtain each function's exact signature, owner, SECURITY DEFINER flag, configuration/search_path, and ACL. This is required before deciding whether any EXECUTE grant should be narrowed. Do not revoke privileges based only on this routine-privilege export.

**No function grants or Production objects were modified.** This analysis is based on the owner-supplied CSV, not a direct database connection.


## Owner-supplied evidence received — function metadata and definitions

File received: `Supabase Snippet Untitled query (19).csv`  
Rows: 8 public functions. All eight are owned by `postgres`.

### Metadata summary

| Function | SECURITY DEFINER | function_config / search_path |
|---|---:|---|
| `is_active_admin()` | Yes | empty search_path (`""`) |
| `is_kini007_admin()` | Yes | `public` |
| `kini007_review_membership_payment(uuid,boolean)` | Yes | `public` |
| `kini007_set_affiliate_commission_updated_at()` | No | `public` |
| `kini007_sync_product_category_fields()` | No | empty search_path (`""`) |
| `kini007_validate_membership_insert()` | Yes | empty search_path (`""`) |
| `kini007_validate_payment_insert()` | Yes | empty search_path (`""`) |
| `update_product_price_timestamp()` | No | no function-level config reported |

### Positive controls observed in the supplied definitions

- `is_active_admin()` uses an empty search_path and schema-qualifies `public.admin_users` and `auth.uid()`.
- Both membership/payment validation triggers use an empty search_path and schema-qualified table references. They check that `auth.uid()` is present and matches `NEW.seller_id`, enforce pending status, and prevent seller-supplied approval/review metadata.
- `kini007_sync_product_category_fields()` is not SECURITY DEFINER and uses an empty search_path with schema-qualified table references.
- `kini007_review_membership_payment()` checks `public.is_kini007_admin()`, locks the payment and membership rows with `FOR UPDATE`, requires both to be pending and seller IDs to match, and updates payment and membership status in the same function transaction.

### Findings requiring remediation design review

**1. SECURITY DEFINER functions with `search_path=public`**
- `is_kini007_admin()`
- `kini007_review_membership_payment(uuid,boolean)`

Both use SECURITY DEFINER while setting search_path to `public`. Their definitions include an unqualified `auth.uid()` call. Prefer a hardened empty search_path and schema-qualify every non-catalog object/function reference (for example, `auth.uid()` and `public.is_kini007_admin()`). Review every reference before changing configuration. This is a hardening recommendation; the CSV alone does not prove exploitability.

**2. Payment amount/currency validation is not visible in the review function**
The supplied `kini007_review_membership_payment` definition verifies pending state, ownership linkage, and duration code, but does not compare the payment's submitted amount/currency/reference against the authoritative membership price or a trusted exchange-rate snapshot. The membership insert trigger sets the membership `amount_usd` from the official price table, but the review function does not visibly compare payment amount to that amount. Confirm actual payment table columns, currency rules, and payment evidence requirements before designing a fix.

**3. Admin helper duplication**
`is_active_admin()` and `is_kini007_admin()` both check `public.admin_users` for `auth.uid()` with `is_active=true`. They appear functionally similar, but confirm all policy/function callers before consolidating. The first uses a safer empty search_path; the second uses `public`.

**4. Trigger functions**
The commission timestamp, category sync, membership/payment validation, and product price timestamp functions return `trigger`. Direct EXECUTE grants to API roles are generally unnecessary for ordinary trigger firing. Confirm exact trigger dependencies before considering removal of direct RPC grants.

### Evidence limitations

This is analysis of owner-supplied exported definitions, not a direct live database query by the auditor. The export does not include trigger dependency mappings, all callers, actual payment schema values, or a live behavior test. No function definition, ACL, or Production setting has been modified.

## Status

No result is claimed until the owner supplies the CSV exports. The auditor cannot directly connect to the Supabase Production project from this repository review. No Production SQL changes, deployment, or merge to `main` were performed.
