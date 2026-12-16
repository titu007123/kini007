-- KINI007 Storage identity-bucket remediation
-- STAGING ONLY — OWNER-APPROVED CONFIGURATION; NOT YET EXECUTED.
--
-- Owner approval recorded: 16 December 2026.
-- Approved maximum file size: 10 MiB (10,485,760 bytes).
-- Approved MIME allowlist: application/pdf, image/jpeg, image/png.
-- Target bucket: seller-identity-documents (must remain private).
--
-- Evidence basis: Section 16 exports (16 Dec 2026).
-- Existing policies:
--   * Sellers upload own identity documents (authenticated INSERT; first folder = auth.uid())
--   * Sellers view own identity documents (authenticated SELECT; first folder = auth.uid())
--   * Active admins can view seller identity documents (authenticated SELECT; is_active_admin())
--
-- No bucket-specific UPDATE or DELETE policy was present in the supplied inventory.
--
-- IMPORTANT:
-- 1. This file is authorized for STAGING preparation only. Do not run against Production.
-- 2. Confirm the Supabase dashboard project is the dedicated STAGING project before any execution.
-- 3. The approved size/MIME values are business decisions; actual settings are not yet applied.
-- 4. This draft preserves existing policies and does NOT create UPDATE/DELETE policies.
--    Document replacement/deletion needs a separately approved workflow, audit requirements,
--    and tests first.
-- 5. This draft does not add seller-profile eligibility checks because the authoritative
--    approval/status column and business rule have not been confirmed.
-- 6. Test upload, download, signed URL, cross-seller denial, admin review, oversized file
--    rejection, and disallowed MIME rejection in staging.

-- ---------------------------------------------------------------------------
-- A. READ-ONLY PREFLIGHT — run only after confirming the STAGING project
-- ---------------------------------------------------------------------------

select
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types
from storage.buckets
where id = 'seller-identity-documents';

select
    policyname,
    permissive,
    roles,
    cmd,
    qual,
    with_check
from pg_policies
where schemaname = 'storage'
  and tablename = 'objects'
  and (
      coalesce(qual, '') ilike '%seller-identity-documents%'
      or coalesce(with_check, '') ilike '%seller-identity-documents%'
  )
order by policyname, cmd;

-- Expected preflight:
-- * Exactly one bucket row.
-- * public = false.
-- * The three policy names listed above are present.
-- * No unexpected policy grants broader access to this bucket.
-- If any expectation fails, STOP and review before proceeding.

-- ---------------------------------------------------------------------------
-- B. OWNER-APPROVED STAGING CHANGE — intentionally commented out
-- ---------------------------------------------------------------------------
-- Approved values:
--   file_size_limit = 10485760 bytes (10 MiB)
--   allowed_mime_types = application/pdf, image/jpeg, image/png
--
-- Uncomment and run ONLY in the confirmed STAGING project after capturing
-- the current values and completing the preflight review.
--
-- begin;
--
-- do $$
-- begin
--   if not exists (
--     select 1
--     from storage.buckets
--     where id = 'seller-identity-documents'
--       and public = false
--   ) then
--     raise exception
--       'STOP: seller-identity-documents bucket missing or not private; no change made';
--   end if;
--
--   if (
--     select count(*)
--     from pg_policies
--     where schemaname = 'storage'
--       and tablename = 'objects'
--       and policyname in (
--         'Sellers upload own identity documents',
--         'Sellers view own identity documents',
--         'Active admins can view seller identity documents'
--       )
--   ) <> 3 then
--     raise exception
--       'STOP: expected identity-bucket policies are not all present; no change made';
--   end if;
-- end
-- $$;
--
-- update storage.buckets
-- set
--   file_size_limit = 10485760,
--   allowed_mime_types = array[
--     'application/pdf',
--     'image/jpeg',
--     'image/png'
--   ]::text[]
-- where id = 'seller-identity-documents'
--   and public = false;
--
-- -- Verify the proposed settings before committing:
-- select id, name, public, file_size_limit, allowed_mime_types
-- from storage.buckets
-- where id = 'seller-identity-documents';
--
-- commit;
--
-- If validation fails before COMMIT, issue ROLLBACK.

-- ---------------------------------------------------------------------------
-- C. ROLLBACK TEMPLATE — STAGING ONLY; use captured pre-change values
-- ---------------------------------------------------------------------------
-- Do not guess the prior settings. Capture them from the preflight output.
-- Replace the NULLs below with the exact previous values if they were not NULL.
--
-- update storage.buckets
-- set file_size_limit = null,
--     allowed_mime_types = null
-- where id = 'seller-identity-documents';

-- ---------------------------------------------------------------------------
-- D. REQUIRED STAGING TESTS — no tests are executed by this SQL file
-- ---------------------------------------------------------------------------
-- [ ] Anonymous user cannot list/read identity objects.
-- [ ] Seller A can upload only beneath folder <Seller-A-Auth-UID>/.
-- [ ] Seller A can view/download own object.
-- [ ] Seller A cannot view/download Seller B object.
-- [ ] Seller B cannot replace, move, or delete Seller A object.
-- [ ] Active admin can view identity objects through approved admin path.
-- [ ] Non-admin authenticated user cannot view another seller's object.
-- [ ] Files larger than 10 MiB are rejected.
-- [ ] MIME types outside PDF/JPEG/PNG are rejected.
-- [ ] Signed URLs expire as intended and are not logged or exposed publicly.
-- [ ] Existing seller onboarding and admin review flows still work.
--
-- Record test account IDs (not credentials), timestamps, outcomes, and screenshots
-- in the restricted staging evidence log. Never upload real identity documents
-- or production customer/seller files for these tests.
