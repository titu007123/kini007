-- KINI007 Storage identity-bucket remediation
-- STAGING ONLY — DRAFT; NOT APPROVED FOR EXECUTION.
--
-- Evidence basis: Section 16 exports (16 Dec 2026).
-- Existing bucket: seller-identity-documents (private).
-- Existing policies:
--   * Sellers upload own identity documents (authenticated INSERT; first folder = auth.uid())
--   * Sellers view own identity documents (authenticated SELECT; first folder = auth.uid())
--   * Active admins can view seller identity documents (authenticated SELECT; is_active_admin())
--
-- No bucket-specific UPDATE or DELETE policy was present in the supplied inventory.
--
-- IMPORTANT:
-- 1. Do not run this file against Production.
-- 2. First confirm the Supabase dashboard project is a dedicated STAGING project.
-- 3. The 10 MiB limit and PDF/JPEG/PNG allowlist below are PROVISIONAL proposals,
--    not user-approved business requirements.
-- 4. This draft deliberately preserves existing policies and does NOT create
--    UPDATE/DELETE policies. Document replacement/deletion needs an owner-approved
--    workflow, audit requirements, and tests first.
-- 5. This draft does not add seller-profile eligibility checks because the
--    authoritative approval/status column and business rule have not been confirmed.
-- 6. Test upload, download, signed URL, cross-seller denial, admin review,
--    oversized file rejection, and disallowed MIME rejection in staging.

-- ---------------------------------------------------------------------------
-- A. READ-ONLY PREFLIGHT — safe to run in a confirmed staging project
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
-- B. PROPOSED STAGING CHANGE — intentionally commented out
-- ---------------------------------------------------------------------------
-- Proposed values:
--   file_size_limit = 10485760 bytes (10 MiB)
--   allowed_mime_types = application/pdf, image/jpeg, image/png
--
-- Obtain explicit owner approval for these values and confirm application
-- compatibility before uncommenting and running ONLY in STAGING.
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
-- C. ROLLBACK TEMPLATE — STAGING ONLY; replace with captured prior values
-- ---------------------------------------------------------------------------
-- Do not guess the prior settings. Capture them from the preflight output.
-- Example only, if the pre-change values were NULL:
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
-- [ ] Files larger than 10 MiB are rejected (if proposed limit approved).
-- [ ] MIME types outside PDF/JPEG/PNG are rejected (if allowlist approved).
-- [ ] Signed URLs expire as intended and are not logged or exposed publicly.
-- [ ] Existing seller onboarding and admin review flows still work.
--
-- Record test account IDs (not credentials), timestamps, outcomes, and screenshots
-- in the restricted staging evidence log. Never upload real identity documents
-- or production customer/seller files for these tests.
