# KINI007 — Free-plan database export and preservation runbook

**Date:** 16 December 2026  
**Target project shown in owner screenshots:** `kini007-staging`  
**Project ref visible in dashboard URL:** `kffnayajsohtxlmyvddc`  
**Current branch label shown:** `main — PRODUCTION`  
**Plan:** Free  
**Purpose:** Create an owner-controlled logical export before any staging remediation.  
**Execution status:** Instructions only; no export has been run by the reviewer.

## 1. Safety boundary

- Do not upgrade the plan for this workflow.
- Do not create, reset, delete, restore, or switch branches as part of this runbook.
- Do not execute remediation SQL against this project.
- The dashboard's `main — PRODUCTION` label means treat this database as Production until the owner verifies otherwise. The project name `kini007-staging` is not sufficient proof that it is disposable staging.
- Never paste database passwords, connection strings, Supabase access tokens, service-role keys, or other secrets into chat, GitHub, screenshots, or a public repository.
- Store all backup files locally in an encrypted, access-restricted location. Never commit database dumps or identity/payment data to GitHub.

## 2. Free-plan backup facts

Supabase documentation states that Free-plan projects do not receive automatic daily database backups. Free projects should regularly export their data using the Supabase CLI `db dump` command. The CLI dump excludes Supabase-managed schemas such as `auth` and `storage`; the default dump also excludes table data and custom roles unless the corresponding flags are supplied.

Official references:
- https://supabase.com/docs/guides/platform/backups
- https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore
- https://supabase.com/docs/reference/cli/introduction

A database dump does **not** back up the actual file bytes stored through Supabase Storage. Storage objects need a separate, carefully controlled export. This runbook does not yet attempt that export.

## 3. Preparation — do not run commands until these checks are complete

1. Confirm the dashboard project URL and project reference. The screenshot shows project ref `kffnayajsohtxlmyvddc`; verify it in the dashboard before use.
2. Confirm the owner has access to the database password. If unknown, do not reset it yet; password rotation can affect existing integrations.
3. Install the Supabase CLI and Docker Desktop only from official sources, if not already installed.
4. Obtain the database connection string from the project's **Connect** panel. Prefer a Session pooler connection string if the computer/network cannot use IPv6 direct connections.
5. Keep the connection string private. Do not send it to ChatGPT or save it in a repository.
6. Create a local backup directory on an encrypted drive, for example `KINI007-backup-2026-12-16`.

## 4. Export roles, schema, and data

Use Windows PowerShell. Replace the placeholder locally with the connection string copied from the Supabase Connect panel. Do not include the real value in chat or GitHub.

```powershell
$env:SUPABASE_DB_URL = "PASTE_CONNECTION_STRING_LOCALLY_ONLY"
```

Then run the following commands from PowerShell after installing the Supabase CLI and Docker Desktop:

```powershell
supabase db dump --remote="$env:SUPABASE_DB_URL" -f roles.sql --role-only
supabase db dump --remote="$env:SUPABASE_DB_URL" -f schema.sql
supabase db dump --remote="$env:SUPABASE_DB_URL" -f data.sql --data-only --use-copy -x "storage.buckets_vectors" -x "storage.vector_indexes"
```

Run the commands from the protected backup directory. The CLI prints a `Target:` line identifying the database it resolved. STOP if it does not match the intended project/database. Do not proceed on a target mismatch.

The commands create three separate logical export files: `roles.sql`, `schema.sql`, and `data.sql`.

The official Supabase guide notes that direct database connections may require IPv6. If IPv6 is unavailable and there is no IPv4 add-on, use the Session pooler connection string from the Connect panel.

## 5. Verify the exports locally

After the commands finish:
- Confirm all three files exist and have non-zero size.
- Record file sizes and timestamps in a local backup log.
- Open the beginning and end of each file in a text editor to confirm it is readable SQL. Do not upload or share the files.
- Keep a second encrypted copy on a separate storage device.
- Do not claim the backup is complete until a restore test has been performed on a separate disposable project.

## 6. Storage files are a separate backup

The database dump does not include the actual uploaded identity documents, product images, or videos stored in Supabase Storage. It may include database metadata only, and CLI dump excludes the managed `storage` schema. Do not download identity documents into an unencrypted folder. Plan a separate owner-authorized Storage object export to encrypted local storage, preserving object paths and metadata, with access restricted to the project owner.

Never use real seller identity documents as test fixtures in a staging project.

## 7. Restore test — not authorized yet

Do not restore into the existing `kini007-staging` project. A restore can overwrite current data. A restore test must use a separate, disposable project with adequate capacity and owner approval. Verify schema, row counts, functions, triggers, RLS policies, and application behavior before treating the export as recoverable.

## 8. Current status

- [x] Free-plan backup limitation documented.
- [x] Safe export commands documented.
- [ ] CLI and Docker availability confirmed on owner's computer.
- [ ] Connection target verified.
- [ ] Roles export completed.
- [ ] Schema export completed.
- [ ] Data export completed.
- [ ] Storage object files separately exported.
- [ ] Restore test completed on a separate disposable project.

**No SQL command, export, restore, or Production change has been executed by the reviewer.**
