# KINI007 Fresh Schema Evidence Export — Runbook

**Purpose:** Collect a current, read-only metadata snapshot to complete the Source-to-Target Schema Mapping & Gap Analysis.  
**Branch:** `release/production-preparation`  
**Execution:** Supabase SQL Editor, against the intended KINI007 project.  
**Safety:** The companion SQL contains catalog/metadata SELECT statements only. It does not change tables, data, policies, grants, Storage settings or deployment.

## Files

- `docs/KINI007_FRESH_SCHEMA_EVIDENCE_EXPORT_READONLY.sql` — query pack.
- `docs/KINI007_FRESH_SCHEMA_EVIDENCE_EXPORT_RUNBOOK.md` — this runbook.

## Owner execution steps

1. Open the correct KINI007 Supabase project and SQL Editor.
2. Open the companion SQL file from this branch and copy its full contents.
3. Run the script. If the SQL Editor limits multiple result grids, run one numbered query section at a time.
4. Export each result grid as CSV. Keep the query number in each filename, for example `schema-export-02-relations.csv`.
5. Before sharing function definitions (query 9), inspect for embedded credentials, tokens, private URLs or other secrets. Redact any secret values without changing the surrounding SQL logic.
6. Do not export application rows, seller identity documents, identity numbers, bank account numbers, payment credentials or customer personal data.
7. Upload the CSV exports here. The minimum required set is queries 1–8, 10–15; query 9 is required for functions that handle membership/payment review, order/payment processing, payouts or journal posting.

## What this evidence will settle

- Current public tables/views/sequences and their ownership/RLS flags.
- Exact columns, data types, defaults and nullability.
- Primary/foreign/unique/check constraints and indexes.
- RLS policies on public tables and Storage objects.
- Triggers and public routine definitions/settings.
- Table/column/sequence privileges.
- Storage bucket visibility and limits.
- Whether likely order, payment, payout, refund, finance, journal, transaction or settlement objects already exist.
- Whether a migration ledger relation exists (ledger absence is not proof that no manual SQL was applied).

## Important limitations

- These queries inspect metadata; they do not validate actual business data or prove that a payment settled.
- The function-definition export may expose sensitive hard-coded values if any exist. Review and redact secrets before upload.
- Storage query returns bucket metadata; Storage policies are in the RLS policy result for `storage.objects`.
- The SQL pack does not inspect Edge Function source, GitHub Actions secrets, external payment provider dashboards, bank statements or third-party systems. Those require separate evidence.
- Do not make GRANT/REVOKE, RLS, schema or data changes based on this export alone.

## Exit criteria

The next mapping revision can be completed when the owner supplies the CSV exports and confirms whether any external order/payment/payout system is used. The analysis will then map each verified source column to a target field, mark missing/extra fields, classify transformations and dependencies, and update the gap register.

**No Production schema/data changes are authorized by this runbook.**
