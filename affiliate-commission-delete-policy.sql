-- KINI007: allow allowlisted admins to permanently delete affiliate commission records.
-- Run once in Supabase SQL Editor as project owner.
-- This does not delete or modify any existing commission records.

grant delete on table public.affiliate_commissions to authenticated;

drop policy if exists "KINI007 admins can delete affiliate commissions"
  on public.affiliate_commissions;

create policy "KINI007 admins can delete affiliate commissions"
on public.affiliate_commissions
for delete
to authenticated
using (public.is_kini007_admin());
