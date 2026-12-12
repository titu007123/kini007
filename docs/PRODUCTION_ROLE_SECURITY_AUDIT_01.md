# KINI007 Production Role Security Audit — Export 01

**Status:** Read-only review of owner-supplied CSV  
**Source:** Supabase Snippet Untitled query (12).csv  
**Rows:** 5 roles  
**Change control:** No role attributes or Production configuration were changed by the auditor.

## 1. Role attribute results

| Role | Superuser | Inherit | Create role | Create DB | Can login | Replication | BYPASSRLS |
|---|---:|---:|---:|---:|---:|---:|---:|
| anon | No | Yes | No | No | No | No | No |
| authenticated | No | Yes | No | No | No | No | No |
| postgres | No | Yes | Yes | Yes | Yes | Yes | Yes |
| service_role | No | Yes | No | No | No | No | Yes |
| supabase_admin | Yes | Yes | Yes | Yes | Yes | Yes | Yes |

## 2. Findings

### A. Client roles do not have BYPASSRLS in this export

The `anon` and `authenticated` roles have `rolbypassrls = false`, and neither is a superuser. This is positive: their table requests remain subject to RLS where RLS is enabled, subject to the full privilege and execution model.

### B. service_role has BYPASSRLS

The `service_role` role has `rolbypassrls = true`. This is expected in Supabase service-role architecture, but it is highly privileged. Never expose the service-role key in browser JavaScript, public repositories, client-side configuration, or user-downloadable assets. Keep it only in trusted server-side environments and restrict who can access it.

### C. postgres and supabase_admin are highly privileged

`postgres` can create roles/databases, login, replicate, and bypass RLS. `supabase_admin` is a superuser and also has role/database creation, login, replication, and BYPASSRLS attributes. These are administrative roles; do not use their credentials in application clients.

### D. No client role can login directly

The export shows `rolcanlogin = false` for anon, authenticated, and service_role. These are API execution roles, not direct-login database accounts. This is consistent with Supabase's API role model.

## 3. Reconciliation with broad table privileges

Earlier owner-supplied effective privilege results showed `anon` and `authenticated` with seven tested table privileges on all 15 public tables. The current role export shows neither role has BYPASSRLS or superuser status. Therefore RLS remains an important row-level control for those client roles, but the broad table ACLs remain a least-privilege concern. RLS does not neutralize TRUNCATE, TRIGGER, or REFERENCES privileges.

The `service_role` role has BYPASSRLS, so its broad table privileges must be treated as highly sensitive. Its key must remain server-side only.

## 4. Required follow-up

1. Search the repository and deployed frontend bundle for any service-role key exposure. Do not paste secrets into chat or commit them to GitHub.
2. Confirm service-role usage is limited to trusted server-side processes and authorized administrators.
3. Inspect role memberships and inherited privileges separately; this export only shows role attributes.
4. Continue the table-by-table ACL remediation design. Preserve public catalogue reads, anonymous affiliate click ingestion if still required, seller-owned operations, and admin workflows.
5. Review column-level grants, sequence privileges, function EXECUTE ACLs, SECURITY DEFINER owners/search paths, and Storage policies.
6. Do not alter BYPASSRLS or administrative role attributes directly; Supabase-managed role behavior may be required by the platform.

## 5. Change-control statement

This audit is based on the owner-supplied CSV. The auditor did not independently connect to Supabase. No Production role attributes, grants, policies, data, deployment, or main branch content were modified. This is not authorization to change role attributes or execute remediation SQL.
