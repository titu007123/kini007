# KINI007 — Consolidated Production Readiness Gap Report

**Assessment date:** 16 December 2026  
**Repository:** `titu007123/kini007`  
**Preparation branch:** `release/production-preparation`  
**Supabase project:** `evyjhwbijoxquorfqqcy`  
**Assessment type:** Evidence-based, read-only schema and configuration review  
**Status:** Production readiness is **not established**. No remediation or deployment is authorized by this report.

---

## 1. Executive summary

A read-only evidence collection was completed against the Supabase project using the owner-operated SQL Editor. The evidence covers database identity, public tables and RLS flags, columns, foreign keys, indexes, RLS policies, triggers, function metadata and selected function definitions, table and column privilege views, sequence privileges, Storage bucket metadata, migration-ledger presence, and a name-based search for order/payment/finance objects.

The evidence identifies material security and operational gaps that require resolution or explicit acceptance before production approval. The most significant issues are:

1. Broad table-level privileges are present for `anon` and `authenticated` across the 15 inventoried public tables, including `TRUNCATE`, `TRIGGER`, and `REFERENCES`. RLS does not replace least-privilege grants.
2. Sensitive seller identity, seller payment-method, membership, and commission columns appear in the `role_column_grants` results for client-facing roles. Because table-level grants can also surface as column access in this view, these results must not be misrepresented as proof of separately granted column ACLs. The broad table grants already establish the need for privilege remediation analysis.
3. Products membership policies include both permissive and restrictive policies. The restrictive policy is combined with permissive policies using AND semantics; therefore the earlier concern that another permissive policy simply OR-bypasses membership enforcement is **not supported**. The exact predicate does, however, allow inactive products and some non-owner cases through its membership condition. This requires policy-intent review and controlled tests before changing it.
4. The membership approval function checks admin authorization, pending states, seller consistency, and duration. It does not compare independently verified payment evidence against a payment amount/currency, and the payment table contains no amount or currency column in the inspected schema. Manual verification controls and an auditable evidence model are therefore required.
5. The expected Supabase migration ledger relation `supabase_migrations.schema_migrations` was not found. This does not prove migrations were never used; it means the expected ledger was not evidenced.
6. The Storage metadata shows the identity-document bucket is private, while product media and general KINI007 media buckets are public. Storage object policies were not included in the completed evidence and must be inspected.
7. The name-based public-schema search found membership payments and seller payment methods, but no obvious dedicated marketplace order, payout, refund, general-ledger, journal, bank-reconciliation, or finance-transaction object. This is not proof that no equivalent exists under another name or outside the public schema.

**Decision:** Do not approve production readiness yet. Continue with privilege-path analysis, Storage policy review, controlled authorization tests, migration/release traceability, and finance architecture decisions. Do not run blanket GRANT/REVOKE statements.

## 2. Scope, method, and evidence limitations

### 2.1 Scope completed

The owner ran read-only SQL queries in Supabase SQL Editor and supplied CSV exports/screenshots. The first identity query reported:

- Database: `postgres`
- Connected role: `postgres`
- Current schema: `public`
- PostgreSQL: `17.12`
- Check timestamp: `2026-12-16 06:03:18 UTC`

The public relation inventory returned 15 base tables. All 15 were owned by `postgres`, had RLS enabled, and had FORCE RLS disabled.

Other completed evidence:
- 15 public tables and their RLS flags
- 137 column rows across two exports (100-row initial export plus 37 rows for the remaining seller/store/video tables)
- 12 foreign-key column relationships
- 31 public indexes
- 42 public RLS policies across 13 tables
- 7 trigger event rows representing 5 trigger names
- 8 public functions
- 5 selected function definitions
- Table grants for `anon`, `authenticated`, `service_role`, and `postgres`, collected in split exports to work around the 100-row display/export limit
- Column privilege view exports for selected sensitive tables
- 7 public sequences and 28 sequence privilege rows
- 4 Storage bucket metadata rows
- Expected migration-ledger relation lookup
- Name-based object search for order/payment/payout/refund/finance/ledger/journal/account/transaction

### 2.2 Limitations

This was not a penetration test, live API authorization test, data-access test, or independent database connection by the reviewer. Findings are based on owner-supplied exports and static function/policy definitions.

The following were not fully verified:
- Effective privileges after role inheritance, PUBLIC grants, default privileges, column ACL provenance, and all role memberships
- Actual PostgREST/API access for each role
- Effective Storage object access, signed-URL workflows, and live upload/download/replace/delete behavior (policy inventory completed in Section 16)
- Full function definitions for all eight routines (five selected definitions were supplied)
- All schemas and objects outside `public`
- Full Git history, deployment artifacts, Supabase Edge Functions, project secrets, and CI/CD secrets
- Actual migration history and release-to-database reconciliation
- Payment provider settlement evidence, bank statements, seller payout operations, refunds, and accounting ledgers
- Runtime behavior under controlled authenticated and anonymous test accounts

A result absent from a name-based search is not proof that no equivalent capability exists. A grant in metadata is not, by itself, proof that an API caller can access a row; RLS and the effective role path also matter.

## 3. Confirmed evidence inventory

### 3.1 Public tables and RLS

The 15 inventoried public base tables were:

`admin_users`, `affiliate_clicks`, `affiliate_commissions`, `kini007_country_categories`, `kini007_flat_migration_backup_categories`, `kini007_flat_migration_backup_products`, `kini007_membership_payments`, `kini007_membership_prices`, `kini007_memberships`, `product_categories`, `products`, `seller_payment_methods`, `seller_profiles`, `stores`, and `video_ads`.

All 15 had RLS enabled. FORCE RLS was disabled for all 15. Table ownership was `postgres`.

### 3.2 Foreign keys

The 12 foreign-key column relationships include:
- `admin_users.user_id → users.id` (ON DELETE CASCADE)
- `affiliate_commissions.product_id → products.id` (ON DELETE SET NULL)
- `kini007_membership_payments.membership_id → kini007_memberships.id` (ON DELETE CASCADE)
- `kini007_membership_payments.reviewed_by → users.id` (ON DELETE NO ACTION)
- `kini007_membership_payments.seller_id → users.id` (ON DELETE CASCADE)
- `kini007_memberships.approved_by → users.id` (ON DELETE NO ACTION)
- `kini007_memberships.seller_id → users.id` (ON DELETE CASCADE)
- `product_categories.parent_id → product_categories.id` (ON DELETE SET NULL)
- `products.category_id → product_categories.id` (ON DELETE SET NULL)
- `products.seller_id → seller_profiles.user_id` (ON DELETE SET NULL)
- `seller_payment_methods.seller_id → seller_profiles.user_id` (ON DELETE CASCADE)
- `seller_profiles.user_id → users.id` (ON DELETE CASCADE)

**Risk:** Cascading deletion from `users` can remove membership and payment records, seller profiles, payment methods, and admin allowlist rows. This is a financial-history retention and account-lifecycle design concern. Confirm whether Auth user deletion is permitted operationally and define retention/soft-delete policy before launch.

### 3.3 Indexes

31 indexes were inventoried. The export showed two unique indexes on `product_categories.slug`:
- `product_categories_slug_key`
- `product_categories_slug_uidx`

They appear potentially redundant, but do not drop either until confirming which index backs a constraint and reviewing dependencies. Several FK columns did not have an obvious dedicated index in the supplied index list; validate with query plans and expected workload rather than adding indexes indiscriminately.

### 3.4 RLS policies

42 policies were returned across 13 public tables. Backup tables were not represented in that policy export and should be assessed for intended exposure and grants.

**Products membership-policy interpretation (corrected):**
- `Active sellers can insert own products` is PERMISSIVE.
- `Sellers can update own products` is PERMISSIVE.
- `kini007_membership_required_for_seller_insert` is RESTRICTIVE.
- `kini007_membership_required_for_seller_update` is RESTRICTIVE.

PostgreSQL combines permissive policies with OR and restrictive policies with AND. Therefore the restrictive membership policy is not simply bypassed by another permissive policy. The actual restrictive `WITH CHECK` predicate permits the check when `seller_id IS DISTINCT FROM auth.uid()`, or `is_active = false`, or an active unexpired membership exists. For a seller's own active product, an active membership is required; an inactive product can satisfy the predicate without membership. The update restrictive policy has `USING true` and the membership predicate in `WITH CHECK`, so test the exact expired-seller update/deactivation/reactivation cases. Do not label this a confirmed bypass.

Other policy areas requiring review:
- Public active-product read and anonymous affiliate-click insertion
- Seller own-row access to profile and payment-method records
- Admin-only commission management, including DELETE
- Membership and payment seller submission and admin review
- Public active/scheduled read policies for stores and video ads

### 3.5 Triggers and functions

Seven trigger event rows represented five trigger names:
- Affiliate commission updated-at trigger (UPDATE)
- Membership payment validation trigger (INSERT)
- Membership insert validation trigger (INSERT)
- Product price timestamp trigger (INSERT and UPDATE)
- Product category synchronization trigger (INSERT and UPDATE)

Eight public functions were inventoried. Five definitions were inspected:
- `is_active_admin()`
- `is_kini007_admin()`
- `kini007_review_membership_payment(uuid, boolean)`
- `kini007_validate_membership_insert()`
- `kini007_validate_payment_insert()`

The two admin-check functions query `admin_users` for the authenticated UID and active flag. They are functionally similar, but consolidation requires caller/dependency review.

The membership insert trigger validates seller identity, requires pending status, fetches the official plan price from `kini007_membership_prices`, overwrites `amount_usd` with that official value, and clears approval/start/expiry fields.

The payment insert trigger validates seller identity, requires pending status, confirms that the membership belongs to the seller and is pending, and clears review metadata.

The payment-review function:
- Calls `is_kini007_admin()`
- Locks payment and membership rows
- Requires both records to be pending and seller IDs to match
- Rejects both records together when approval is false
- On approval, maps monthly/quarterly/half-yearly/yearly durations to 1/3/6/12 months, marks payment verified, and activates the membership

The payment table columns inspected were `id`, `membership_id`, `seller_id`, `payment_method`, `transaction_reference`, `payer_note`, `status`, `created_at`, `reviewed_at`, and `reviewed_by`. There is no payment amount or currency column in this schema export. The approval function does not itself validate an amount/currency or reconcile a provider/bank settlement reference. Manual evidence review may exist outside the database; that workflow was not evidenced. Treat this as a payment-verification control gap, not proof that every payment is approved without checking.

Two SECURITY DEFINER functions use `search_path = public` (`is_kini007_admin`, `kini007_review_membership_payment`). Other inspected SECURITY DEFINER functions use an empty search path and schema-qualified references. Review and harden the public search-path functions after dependency review. Do not change them without testing.

### 3.6 Table and column privileges

The split table-grant exports show, for each of `anon`, `authenticated`, `service_role`, and `postgres`, all seven table privileges on each of the 15 public tables:
- SELECT
- INSERT
- UPDATE
- DELETE
- TRUNCATE
- REFERENCES
- TRIGGER

For `anon`, `authenticated`, and `service_role`, `is_grantable = NO`. For `postgres`, `is_grantable = YES`.

**Critical least-privilege concern:** `anon` and `authenticated` have table-level grants that include TRUNCATE and TRIGGER across all 15 inventoried tables. RLS is not a substitute for removing unnecessary table-level capabilities. Do not apply a blanket REVOKE: first inspect PUBLIC grants, role memberships, default privileges, service dependencies, functions, and the exact required CRUD paths.

The `role_column_grants` exports for selected sensitive tables show INSERT, SELECT, UPDATE, and REFERENCES for client-facing roles on many columns. These views can reflect table-level grants as effective column access; the exports do not by themselves prove that each column was separately granted. The underlying broad table grants are already confirmed and are the primary finding. Use `pg_attribute.attacl` or a carefully scoped ACL query if separate column-level grants must be distinguished.

Sensitive data domains represented include seller identity fields, seller bank/payment-method fields, membership approval/status fields, and affiliate commission amounts. Their exposure must be assessed using effective privileges plus RLS/API tests. Do not describe these grants alone as a confirmed public data breach.

### 3.7 Sequences

Seven public sequences were found:
- `affiliate_clicks_id_seq`
- `affiliate_commissions_id_seq`
- `product_categories_id_seq`
- `products_id_seq`
- `seller_payment_methods_id_seq`
- `stores_id_seq`
- `video_ads_id_seq`

The 28 privilege rows show USAGE for `anon`, `authenticated`, `service_role`, and `postgres` on each sequence. Only `postgres` has grant option. Review whether anonymous/authenticated sequence usage is needed for the app's insert paths.

### 3.8 Storage buckets and object policies

Four buckets were found:

| Bucket | Public | Size limit | Allowed MIME types |
|---|---:|---:|---|
| `kini007-media` | Yes | 100 MiB | JPEG, PNG, WebP, GIF, MP4, WebM |
| `seller-identity-documents` | No | Not set | Not set |
| `seller-product-images` | Yes | 5 MiB | JPEG, PNG, WebP |
| `seller-product-videos` | Yes | 50 MiB | MP4, WebM |

**Section 16 Storage RLS evidence (owner-supplied exports 78 and 79, 16 December 2026):** The `storage.objects` policy inventory returned 15 policies. The bucket-specific search returned three policies for `seller-identity-documents`:

- `Sellers upload own identity documents` — PERMISSIVE, role `authenticated`, INSERT; `WITH CHECK` requires bucket_id to match and the first folder segment to equal `auth.uid()::text`.
- `Sellers view own identity documents` — PERMISSIVE, role `authenticated`, SELECT; `USING` requires bucket_id to match and the first folder segment to equal `auth.uid()::text`.
- `Active admins can view seller identity documents` — PERMISSIVE, role `authenticated`, SELECT; `USING` requires the bucket_id to match and `is_active_admin()`.

No bucket-specific UPDATE or DELETE policy appeared in the supplied policy inventory. This supports the conclusion that a seller replace/update or delete path was not evidenced; it does not prove every possible access path is impossible, because effective privileges, role inheritance, service-role use, and other applicable policies must also be considered.

The private identity bucket is directionally appropriate. Its bucket metadata had no file-size limit and no MIME allowlist. The existing upload policy checks authenticated UID folder ownership but does not check seller profile existence/approval or file type. Do not invent a seller-eligibility predicate until the authoritative profile status column and business rule are confirmed.

**Section 16 access matrix (policy evidence only):**

| Actor | Upload | View | Update/replace | Delete |
|---|---|---|---|---|
| Anonymous | No matching policy | No matching policy | No matching policy | No matching policy |
| Authenticated seller | Own UID first-level folder | Own UID first-level folder | No bucket-specific policy evidenced | No bucket-specific policy evidenced |
| Active admin | No bucket-specific INSERT policy evidenced | Bucket-wide SELECT via `is_active_admin()` | No bucket-specific policy evidenced | No bucket-specific policy evidenced |
| Service role | Privileged server-side path may bypass RLS; not tested | Same | Same | Same |

This is a policy inventory, not a live API test. No upload/download/replace/delete operation was executed. Signed URL behavior was not tested. Do not describe the exports as proof of a breach or as a complete effective-access test.

The remediation draft is `docs/KINI007_STORAGE_IDENTITY_BUCKET_REMEDIATION_STAGING_ONLY_DRAFT.sql`. It is explicitly staging-only, proposes a 10 MiB limit and PDF/JPEG/PNG allowlist as provisional values, preserves the three existing policies, and deliberately does not create UPDATE/DELETE policies or change Production. The proposed values and any future replace/delete workflow require owner approval before staging execution.

### 3.9 Migration tracking

`to_regclass('supabase_migrations.schema_migrations')` returned NULL / NOT FOUND. This establishes only that the expected relation was not found under that name. Identify the actual migration source of truth (repository migration files, CLI history, another ledger, or documented manual process) and reconcile it with the live schema.

### 3.10 Order, payout, refund, and finance object search

A name-based search of `public` for order/payment/payout/refund/finance/ledger/journal/account/transaction returned nine objects:
- Table: `kini007_membership_payments`
- Table: `seller_payment_methods`
- Sequence: `seller_payment_methods_id_seq`
- Six indexes, including membership payment reference and status indexes, and affiliate commission order-date/platform-order indexes

No obvious dedicated marketplace order/order-item, seller-payout, refund, general-ledger, journal, bank-reconciliation, or finance-transaction table was returned. This is a name-based search only; verify all schemas and application code before concluding absence.

## 4. Prioritized gap register

| ID | Priority | Gap | Evidence | Required action / exit condition |
|---|---|---|---|---|
| SEC-01 | Critical | Broad `anon` and `authenticated` table grants, including TRUNCATE/TRIGGER/REFERENCES | 15 tables × 7 privileges per role | Build exact role/object privilege matrix including PUBLIC, memberships, defaults and function execution; propose least-privilege changes; owner approval; staging validation |
| SEC-02 | High | Sensitive seller/admin/payment data access path not proven safe | RLS and broad grants; column privilege view results | Test anonymous/authenticated API reads and writes against identity, bank, admin, membership and commission records; verify Storage object policies; capture pass/fail evidence |
| SEC-03 | High | Product membership policy edge cases need explicit verification | Restrictive + permissive policy definitions | Test active/inactive product insert/update for active, expired, and no-membership sellers; document intended rule; remediate only if test differs from policy intent |
| SEC-04 | High | Membership/payment approval lacks database-backed amount/currency/settlement evidence validation | Payment table has no amount/currency; approval function validates state/ownership/duration | Define authoritative payment evidence, amount/currency/FX rules, provider/bank reconciliation, reviewer controls and immutable audit trail |
| SEC-05 | High | SECURITY DEFINER functions with `search_path=public` | Function metadata and definitions | Review dependencies; set secure search path and schema-qualify all references where safe; test RPC/policies/triggers in staging |
| SEC-06 | High | Storage policies not yet audited | Bucket metadata only | Export `storage.objects` policies and test private identity uploads/downloads, owner/admin access, public media upload restrictions |
| FIN-01 | High | Marketplace accounting/payout/refund architecture not evidenced | Public name-based object search and prior source review | Approve target schema for orders, order items, seller commission, payout batches, payout items, refunds/reversals, journals, bank reconciliation and audit events |
| FIN-02 | High | `affiliate_commissions` must not be assumed to be marketplace seller commission ledger | Existing design/source review: affiliate network commission tracking | Keep affiliate network commissions separate from marketplace seller payable/commission accounting |
| OPS-01 | High | Migration source of truth not evidenced by expected ledger | Migration relation lookup NOT FOUND | Identify migration process; produce ordered migration manifest and live-schema reconciliation; test backup/restore evidence |
| DATA-01 | High | Cascading user deletion can remove financial and seller history | FK ON DELETE CASCADE paths | Define soft-delete/retention policy and prevent irreversible loss of required financial records |
| DB-01 | Medium | Potential duplicate unique slug indexes | Two unique indexes on `product_categories.slug` | Identify constraint-backed index and compare definitions/dependencies; remove only if proven redundant and approved |
| DB-02 | Medium | Possible missing indexes on FK columns | 31-index list vs 12 FKs | Review workload/query plans and table size; add only evidence-backed indexes |
| OPS-02 | Medium | FORCE RLS disabled on all 15 tables | Table inventory | Decide whether owner/bypass roles are appropriately restricted; do not enable FORCE RLS without owner/service dependency tests |
| OPS-03 | Medium | Public bucket upload/size/MIME constraints and identity bucket limits need review | Bucket metadata | Set explicit limits and MIME allowlists; verify object policies and application behavior |
| OPS-04 | Medium | Full audit scope incomplete outside public schema and selected functions | Scope limitations | Complete schema-wide object, role membership, default ACL, all function, secret/deployment and API review |

## 5. Recommended remediation sequence

### Phase 0 — Preserve evidence and freeze changes
1. Store all owner-exported CSVs in a restricted audit evidence location; redact any personal or financial data if present.
2. Confirm a fresh Supabase backup and a tested restore point before any later remediation.
3. Keep all work on `release/production-preparation`; do not merge to `main`, deploy, or modify Production during this phase.

**Exit:** Evidence inventory, backup/restore evidence, owner authorization boundary recorded.

### Phase 1 — Complete access-path verification
1. Inventory role attributes, role memberships, PUBLIC grants, schema privileges, default ACLs, function EXECUTE grants, and column ACL provenance.
2. Produce an object-by-object privilege matrix for `anon`, `authenticated`, `service_role`, `postgres`, and PUBLIC.
3. Inspect all policies on `public` and `storage`, including backup tables and Storage objects. Section 16 now supplies the initial identity-bucket policy inventory; effective API tests and signed-URL tests remain outstanding.
4. Use dedicated test accounts and non-production/staging data to test anonymous and authenticated read/write attempts on sensitive records.
5. Test product membership policy edge cases.

**Exit:** Every sensitive table/bucket has an approved access matrix and reproducible pass/fail test evidence.

### Phase 2 — Design security remediation
1. Remove unnecessary client-role table privileges only after confirming exact application dependencies.
2. Restrict admin allowlist management to a server-controlled path; prevent clients from setting or changing admin status.
3. Minimize seller identity and bank data exposure; use private Storage, signed URLs, and narrow owner/admin access.
4. Harden SECURITY DEFINER functions and restrict EXECUTE privileges according to caller requirements.
5. Preserve audit history for commission/payment state changes; avoid hard deletion of financial records.

**Exit:** Reviewed SQL migration scripts, rollback scripts, staging test results, and explicit owner approval. No direct Production execution as part of this report.

### Phase 3 — Financial and marketplace architecture
1. Confirm marketplace order and order-item lifecycle.
2. Define seller commission basis, platform/gateway fee treatment, hold-period start event, weekly payout cutoff, refund/partial-refund reversal, chargeback handling, and seller balance rules.
3. Keep affiliate-network commission tracking separate from marketplace seller payable.
4. Design double-entry journal posting, chart of accounts, payout liability, settlement clearing, bank reconciliation, FX rate source/lock time, and immutable audit events.
5. Define payment evidence requirements for membership approval and a reviewer reconciliation checklist.
6. Confirm membership revenue recognition and refund policy.

**Exit:** Approved financial policy, data model, journal-entry matrix, reconciliation workflow, and migration plan.

### Phase 4 — Release governance
1. Establish the authoritative migration source of truth and ordered migration history.
2. Reconcile staging schema against migration manifest.
3. Run functional, security, payment, seller, admin, Storage, and accounting tests in staging.
4. Validate backup/restore and rollback procedures.
5. Prepare a release checklist with owner sign-off and explicit go/no-go criteria.

**Exit:** Signed readiness checklist and approved deployment plan. This report does not authorize deployment.

## 6. Owner decisions required

The following decisions must be recorded before implementation:
- Which client roles require which CRUD actions on each public table?
- Should seller identity and bank details ever be directly readable by the seller client, or only through narrowly scoped server operations?
- Which admin actions must be server-only?
- What is the approved lifecycle for seller deletion and financial record retention?
- What payment evidence is mandatory for membership approval (reference, amount, currency, payer, provider/bank settlement evidence)?
- What FX source and timestamp determine BDT collection for USD-denominated plan prices?
- What are the marketplace commission base, hold-start event, payout weekday/cutoff, refund and chargeback reversal rules?
- What is the official migration source of truth?
- Which public media uploads are allowed, and who can upload/delete them?

## 7. Production go/no-go assessment

**Current result: NO-GO / NOT YET EVIDENCED.**

This is not a declaration that the live system is compromised. It means the supplied evidence is insufficient to approve production readiness, and several high-impact access-control and financial-control gaps remain unresolved.

Minimum conditions before reconsidering GO:
1. Effective access tests prove anonymous and ordinary authenticated users cannot read or mutate admin, identity, bank, membership approval, or financial records outside approved paths.
2. Least-privilege role grants are documented and validated in staging.
3. Storage policies for private identity documents and public media are tested.
4. Membership/payment approval includes documented and auditable evidence verification.
5. Migration source of truth, backup/restore, rollback, and schema reconciliation are proven.
6. Marketplace accounting, seller payouts, refunds, and reconciliation architecture are approved and implemented or explicitly excluded from launch scope.
7. Owner signs the final release checklist.

---

## Appendix A — Evidence references

Owner-supplied Supabase exports received on 16 December 2026:
- Database identity: query export (20)
- Public table/RLS inventory: (21)
- Columns: (22) and (23)
- Constraints: (24)
- Foreign keys: (25)
- Indexes: (26)
- RLS policies: (27)
- Triggers: (28)
- Function metadata: (29)
- Selected function definitions: (30)
- Table grants: (53)–(61)
- Column privilege views: (62)–(74)
- Sequence privileges: (75)
- Storage buckets: (76)
- Finance/order/payment object search: (77)
- Storage object policy inventory: (78)
- Identity-bucket policy-specific export: (79) and duplicate export (79)(1)

Earlier exports that hit the SQL Editor 100-row cap were supplemented with narrower queries where available. Do not treat a capped export as a complete result unless the corresponding split export is also present.

## Appendix B — Explicit non-actions

During this evidence collection and report preparation:
- No Production table, row, index, policy, function, grant, revoke, sequence, bucket, or setting was changed by the reviewer.
- No Production SQL remediation was run.
- No merge to `main` or deployment was performed.
- No live exploit or data-exfiltration test was performed.
- No payment, bank, seller identity, or customer records were requested as evidence.
