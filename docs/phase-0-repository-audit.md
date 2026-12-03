# KINI007 Phase 0 — Repository Audit
Date: 2026-12-04
Scope: Read-only review of the GitHub repository's visible source and SQL setup files.
Branch: feature/enterprise-finance-foundation

## Executive result
The repository contains an operational manual membership payment workflow and an affiliate commission tracker, but it does not yet contain a complete accounting ledger or payment gateway integration. The proposed Accounts & Finance module must be added alongside these systems through additive, tested database migrations.

This is a source-code audit only. No live Supabase database connection was available during this review, so live table definitions, deployed RLS policies, stored procedures, current data volume, and production settings remain unverified.

## Findings

### 1. Membership
- `membership.js` reads prices from `kini007_membership_prices`.
- Existing plans are Starter, Growth, Business; periods are monthly, quarterly, half_yearly, yearly.
- Checkout creates `kini007_memberships` and `kini007_membership_payments` records with `pending` status.
- The seller enters a payment method and transaction/reference ID. This is a manual proof/reference workflow, not an integrated card gateway.
- `membership-admin.js` approves or rejects using RPC `kini007_review_membership_payment`.
- The RPC implementation and deployed database constraints were not present in the reviewed source files. They must be inspected in the live database before any migration.

### 2. Affiliate commissions
- `affiliate-commission-tracking.sql` defines `affiliate_commissions` with pending, approved, paid, reversed statuses and a unique (platform, network_order_id) constraint.
- `kini007-affiliate-analytics.js` imports records using upsert and allows status updates.
- The UI also permits permanent deletion of commission records, including records marked paid; `affiliate-commission-delete-policy.sql` explicitly grants admin DELETE.
- This is incompatible with the target append-only financial audit trail. Do not silently remove the current feature before a replacement and data-retention plan exists. For the new accounting layer, posted entries must be immutable and corrected by linked reversals. A controlled archival/void process should replace destructive deletion for financially relevant records.

### 3. Admin and access control
- `supabase-admin-setup.sql` creates `admin_users` and `is_kini007_admin()`.
- Other setup scripts create RLS policies for product, category, store, media and affiliate data.
- The scripts are standalone setup files rather than a numbered migration history. Actual deployed policy state can differ from repository files.
- Finance needs explicit role separation (viewer, accountant, finance manager, payment operator, auditor, super admin), least-privilege grants, and server-side authorization. Hiding UI controls is not sufficient.

### 4. Seller marketplace and commission
- `seller-marketplace-setup.sql` adds seller ownership to products and seller-specific policies.
- The reviewed SQL/source did not establish a complete order, seller payable, payout, refund, or 10% commission journal workflow.
- The 10% platform commission rule must be preserved, but its source-of-truth calculation, timing, refund handling and payout linkage need to be identified before posting accounting entries.

### 5. Payment gateway
- No provider-neutral gateway adapter, verified webhook handler, server-side payment intent flow, settlement reconciliation or credential vault was found in the reviewed source tree.
- The current membership payment reference workflow must remain available as a manual fallback until a provider integration is approved and tested.
- Never put merchant secrets in browser JavaScript, public Supabase tables, or GitHub.

## Required live Supabase audit inputs
Before writing a production migration, obtain:
1. Schema-only SQL export (tables, columns, constraints, indexes, views, triggers, functions, grants and RLS policies) for the relevant public schema.
2. Definitions of `kini007_review_membership_payment` and `is_kini007_admin`, plus any commission/payout-related functions.
3. Current RLS policies for `kini007_memberships`, `kini007_membership_payments`, `affiliate_commissions`, `seller_profiles`, orders and payouts if present.
4. Table row counts and status totals for memberships, membership payments, affiliate commissions, orders and payouts. Do not export passwords, API keys, service-role keys, payment secrets, or personal payment credentials.
5. Confirmation of the existing 10% commission calculation source and refund/chargeback policy.

## Safe next actions
1. Take a verified Supabase backup and confirm a restore path.
2. Export the schema and relevant function/RLS definitions from Supabase SQL Editor.
3. Review the export against this report; map existing source events to a new double-entry ledger.
4. Prepare additive, idempotent migrations in a separate test environment.
5. Test posting, reversals, duplicate protection, permissions, and reconciliation before production deployment.

## No production changes made
This audit did not modify live Supabase data, run SQL, change the website, or enable any payment gateway. The only repository change is this documentation file on the feature branch.
