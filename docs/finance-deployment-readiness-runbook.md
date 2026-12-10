# KINI007 Finance Foundation — Deployment Readiness Runbook

**Target:** Supabase Staging only  
**Canonical migration:** `supabase/migrations/20261210000200_finance_foundation_staging_bundle.sql`  
**Status:** PostgreSQL 17 isolated CI passed. Real Supabase Staging deployment has NOT been executed.  
**Production:** Explicitly out of scope.

## 1. Canonical migration path

The `supabase/migrations/` directory contains exactly one Finance migration for this rollout: the combined foundation + hardening bundle named above.

Do not apply the archived standalone foundation/hardening scripts in addition to the bundle; their DDL overlaps. The unrelated admin/membership function hardening script is deferred outside the migration directory because it changes existing public authorization functions and is not part of Finance Phase 1.

The canonical bundle is wrapped in a transaction. Review its full contents and exact branch commit before execution.

## 2. Hard gates — all must be evidenced

- [ ] Verify the Supabase Dashboard project ref is the dedicated Staging project `kffnayajsohtxlmvyddc`. Stop if Production ref `evyjhwbijoxquorfqqcy` is selected.
- [ ] Create a fresh encrypted Staging backup/export.
- [ ] Confirm the backup is non-empty and restore it into a disposable project/database. A backup indicator alone is not a restore test.
- [ ] Record backup time, project ref, operator and secure storage location. Never upload secrets or backup contents to GitHub/chat.
- [ ] Confirm restored Staging schema matches the intended application snapshot. The known Staging restore was schema-only, so operational data was absent.
- [ ] Run Section 3 preflight. Stop if the `finance` schema or any Finance objects already exist unless a reviewed rerun/recovery plan exists.
- [ ] Confirm roles `anon`, `authenticated`, `service_role`, schema/table `auth.users`, and `gen_random_uuid()` exist.
- [ ] Obtain explicit owner/accountant approval for this Staging change window.
- [ ] Ensure no concurrent migration or Finance schema change is underway.

Do not paste database passwords, service-role keys, payment credentials, identity documents, or customer data into chat, GitHub, or SQL files.

## 3. Read-only preflight

Run each SELECT separately in Supabase SQL Editor.

```sql
-- A. Environment metadata. Also verify the project ref in the Dashboard.
select current_database() as database_name,
       current_user as executing_role,
       current_setting('server_version') as postgres_version,
       now() as checked_at;

-- B. Required roles and Supabase Auth objects.
select rolname, rolbypassrls
from pg_roles
where rolname in ('anon','authenticated','service_role')
order by rolname;

select to_regnamespace('auth') as auth_schema,
       to_regclass('auth.users') as auth_users,
       to_regprocedure('gen_random_uuid()') as uuid_generator;

-- C. Existing finance objects: expected to return no rows before first apply.
select n.nspname, c.relname, c.relkind
from pg_namespace n
left join pg_class c on c.relnamespace = n.oid
where n.nspname = 'finance'
order by c.relname;

-- D. Supabase migration history table presence.
select to_regclass('supabase_migrations.schema_migrations') as migration_history_table;
```

If the migration history table exists, separately inspect whether version `20261210000200` is already recorded. Do not manually mark a failed migration as applied.

## 4. Staging execution procedure

1. Verify project ref `kffnayajsohtxlmvyddc` in the Dashboard project selector.
2. Open SQL Editor in that Staging project.
3. Open the canonical bundle from this branch and compare it with the reviewed commit.
4. Execute the full bundle once. Do not apply archived standalone scripts or the deferred admin-function migration.
5. If any error occurs, stop. Save the exact error and execution result; do not rerun blindly or execute selected fragments.
6. Save successful execution output and timestamp.

GitHub Actions validated the bundle on isolated PostgreSQL 17 with minimal Supabase-compatible role/Auth stubs. That does not replace real Supabase Staging validation.

## 5. Read-only postflight verification

Run each query separately and retain outputs.

```sql
-- A. Exactly nine Finance base tables.
select count(*) as finance_base_tables
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'finance' and c.relkind = 'r';

-- B. Every Finance table must have RLS enabled and forced.
select c.relname, c.relrowsecurity, c.relforcerowsecurity
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'finance' and c.relkind = 'r'
order by c.relname;

-- C. Browser roles must not have Finance schema USAGE.
select has_schema_privilege('anon','finance','USAGE') as anon_usage,
       has_schema_privilege('authenticated','finance','USAGE') as authenticated_usage;

-- D. Effective Finance function privileges and hardening.
select p.oid::regprocedure as function_name,
       has_function_privilege('anon',p.oid,'EXECUTE') as anon_execute,
       has_function_privilege('authenticated',p.oid,'EXECUTE') as authenticated_execute,
       has_function_privilege('service_role',p.oid,'EXECUTE') as service_role_execute,
       p.prosecdef as security_definer,
       p.proconfig as function_settings
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'finance'
order by p.oid::regprocedure::text;

-- E. No direct mutation of posted journals/audit log by service_role.
select
  has_table_privilege('service_role','finance.journals','UPDATE') as service_update_journals,
  has_table_privilege('service_role','finance.journal_lines','UPDATE') as service_update_lines,
  has_table_privilege('service_role','finance.audit_log','UPDATE') as service_update_audit,
  has_table_privilege('service_role','finance.audit_log','DELETE') as service_delete_audit;

-- F. Finance triggers.
select c.relname as table_name, t.tgname, pg_get_triggerdef(t.oid,true) as definition
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'finance' and not t.tgisinternal
order by c.relname,t.tgname;

-- G. Currency seeds and legal-entity count.
select currency_code,currency_name,minor_units,is_active
from finance.currencies order by currency_code;
select count(*) as legal_entity_count from finance.legal_entities;
```

Expected results:
- Nine Finance base tables.
- All nine tables have both RLS flags true.
- Browser schema USAGE is false for both roles.
- No Finance function is executable by anon/authenticated; only `finance.post_journal(uuid,uuid)` is executable by `service_role`.
- Service role cannot UPDATE journals/journal_lines or UPDATE/DELETE audit_log.
- BDT and USD are present. No legal entity is auto-created; approved legal-entity details must be supplied separately.

Any mismatch means STOP: do not seed business data or enable application access.

## 6. Smoke test and integration gates

After successful postflight:
1. Review `supabase/tests/finance-foundation-smoke-test.sql` against the deployed bundle.
2. Run it in Staging only. It requires at least one Auth user, inserts temporary finance test data/role, and ends with `ROLLBACK`.
3. Confirm the PASS notice and rollback completion.
4. Test real Supabase Auth, PostgREST/RLS and the intended server-side posting path; CI stubs do not cover all Supabase behavior.
5. Backend must derive `p_posted_by` from a verified authenticated session. Never trust a browser-supplied actor UUID. Keep service-role credentials server-side.
6. Do not enable Finance UI or automatic membership/affiliate posting until authorization and source-event adapters are separately reviewed.

## 7. Rollback and incident handling

The bundle is additive and transaction-wrapped. A SQL error before COMMIT should roll back that execution.

If it commits but postflight/smoke tests fail:
- Stop application integration and preserve logs.
- Prefer restoring the verified pre-deployment Staging backup into a fresh disposable Staging project, then diagnose.
- Do not improvise `DROP SCHEMA finance CASCADE`; dependencies, grants and any test/operational data must be assessed first.
- Never test rollback against Production.
- Record the exact commit, timestamp, SQL error and recovery evidence before retrying.

## 8. Explicit exclusions

This migration does not alter existing commerce/membership tables, plans or prices; seed legal entities, chart of accounts or opening balances; integrate membership/affiliate events; create seller payout/order/refund accounting; configure gateways/credentials; deploy Finance UI; or modify existing public admin/membership functions.

## 9. Readiness decision

| Gate | Status |
|---|---|
| PostgreSQL 17 isolated migration CI | PASS |
| Transactional accounting smoke assertions | PASS |
| CI security invariants | PASS |
| One canonical Finance migration in migrations directory | Prepared |
| Real Staging backup + restore evidence | NOT VERIFIED |
| Real Supabase Staging preflight | REQUIRED |
| Owner/accountant approval | REQUIRED |
| Actual Supabase postflight and smoke test | NOT RUN |
| Production approval | NOT REQUESTED |

**Decision:** Deployment package is prepared. Actual Staging deployment remains conditional. Do not execute until all Section 2 gates are evidenced and approved.
