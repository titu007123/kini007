# KINI007 — Free-plan Manual Backup Runbook (Staging Project)

**Date prepared:** 16 December 2026  
**Target project label:** `kini007-staging`  
**Current branch shown in dashboard:** `main — PRODUCTION`  
**Plan:** Supabase Free  
**Purpose:** Create an owner-controlled logical export before any staging remediation.  
**Execution status:** Not executed. This document is a guided procedure only.

## 1. Safety boundary

- Do not create/delete/reset branches or projects as part of this procedure.
- Do not run remediation SQL, DDL, DML, GRANT, REVOKE, or restore commands.
- Do not paste database passwords, connection strings, access tokens, anon keys, or service-role keys into GitHub, chat, screenshots, or shared documents.
- Confirm the project reference and branch before connecting. The dashboard currently labels the selected `main` branch as `PRODUCTION`; do not assume the project name `kini007-staging` makes this a safe staging database.
- Keep exports encrypted and stored offline or in a private, access-controlled location. Database dumps can contain personal data, identity references, bank details, and other sensitive records.
- A logical dump is not a Supabase-managed daily backup, point-in-time recovery, or a complete project backup.

## 2. Free-plan backup facts

Supabase Free does not include automatic daily database backups. Supabase recommends that Free projects regularly export their data using the Supabase CLI `db dump` command and keep off-site backups.

Official references:
- https://supabase.com/kb/faqs/platform/free-plan-backups
- https://supabase.com/docs/guides/platform/backups
- https://supabase.com/docs/reference/cli/supabase-db-dump

## 3. What a database dump does and does not include

The Supabase CLI `db dump` command excludes Supabase-managed schemas such as `auth`, `storage`, and extension schemas by default. The default dump is schema-only; use `--data-only` to export table data and `--role-only` for custom roles.

Therefore, this procedure must not be described as a complete backup of the Supabase project:
- Auth users and Auth configuration require a separate, carefully planned export.
- Storage file bytes are not included in a database dump. Storage object metadata alone is not the actual uploaded file.
- Edge Functions, secrets, Auth provider settings, SMTP settings, project configuration, and bucket settings require separate inventory/export procedures.
- Do not export or share real seller identity documents for routine testing. If legally required, handle them through a separate encrypted, access-controlled process.

## 4. Prerequisites

On the owner's Windows computer:
1. Install the current Supabase CLI using the official installation instructions: https://supabase.com/docs/guides/cli
2. Install Docker Desktop if the chosen CLI workflow requires it.
3. Create a private local folder, for example `KINI007-backups-2026-12-16`.
4. Ensure sufficient disk space and that the folder is not inside a public GitHub repository.
5. Obtain the database connection details from Supabase Dashboard → Connect, but never send the password or full connection string to anyone.

## 5. Confirm the target before connecting

In Supabase Dashboard, inspect the top project and branch selector:
- Project label should match the intended project.
- Project reference must match the intended project.
- Branch label must be understood. Current screenshot showed `main — PRODUCTION`.
- If any mismatch or uncertainty remains, stop. Do not proceed with a dump until the owner confirms which database is the intended backup target.

## 6. CLI logical exports (owner-operated)

Open PowerShell in the private backup folder. Authenticate the CLI when prompted:

```powershell
supabase login
```

Link the intended project only after confirming its project reference. Replace the placeholder locally; do not publish it:

```powershell
supabase link --project-ref YOUR_CONFIRMED_PROJECT_REF
```

The CLI may prompt for the database password. Enter it only into the trusted local prompt.

Export schema:

```powershell
supabase db dump --linked -f schema.sql
```

Export data separately:

```powershell
supabase db dump --linked --data-only --use-copy -f data.sql
```

If the project uses custom Postgres roles and the owner has confirmed they should be backed up, export them separately:

```powershell
supabase db dump --linked --role-only -f roles.sql
```

Important:
- These commands are export-only; do not use `db push`, `db reset`, `migration up`, or restore commands.
- The Supabase CLI documentation says `db dump` requires a linked project and runs `pg_dump` in a container.
- The default dump excludes managed schemas. Treat schema/data/roles as separate artifacts.
- If any command output indicates a target other than the confirmed project, stop immediately.

## 7. Verify the exported files

After successful export:
- Confirm that `schema.sql` and `data.sql` exist and are non-empty.
- If `roles.sql` was created, restrict access to it; it contains security-sensitive role definitions.
- Record file sizes, export time, CLI version, and the confirmed project reference in a private backup log.
- Generate SHA-256 hashes locally and keep them beside the exports.
- Do not upload dumps to the public repository or paste their contents into chat.
- A successful export command does not prove restoreability. A restore test must be done into a separate disposable database/project only after the owner approves and confirms the target is empty/disposable.

## 8. Separate backup work still required

Before declaring a complete Supabase project backup, plan separate exports for:
- Storage objects and their actual file bytes (not only `storage.objects` metadata).
- Auth users and required Auth configuration.
- Bucket definitions and Storage policies.
- Edge Functions source and required configuration.
- Project settings, Auth providers, redirect URLs, SMTP, webhooks, and secrets inventory (never expose secret values).
- Database extensions and any non-public/custom schemas not covered by the default dump.

## 9. Stop conditions

Stop and ask for review if:
- Dashboard still shows `main — PRODUCTION` and the intended target is not explicitly confirmed.
- The project is unhealthy or connection fails.
- The CLI asks to reset, push, migrate, or overwrite remote objects.
- The export is empty, unexpectedly small, or reports permission/schema errors.
- Any password, token, or secret appears in a screenshot or shared log.

## 10. Current status

- Free-plan manual backup route identified.
- No export has been run.
- No backup file has been verified.
- No restore test has been performed.
- No project, branch, schema, data, Storage object, or setting was changed by this runbook.
