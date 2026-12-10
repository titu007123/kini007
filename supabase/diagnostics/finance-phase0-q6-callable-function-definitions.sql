-- KINI007 Q6 Supplemental S5 — exact callable function definitions
-- READ ONLY. Run this SELECT in the verified Staging project.
-- Review output before sharing; redact any embedded credentials or private values.
select
  p.proname as function_name,
  pg_get_function_identity_arguments(p.oid) as arguments,
  pg_get_function_result(p.oid) as return_type,
  r.rolname as function_owner,
  p.prosecdef as security_definer,
  coalesce(array_to_string(p.proconfig, ', '), '') as function_settings,
  pg_get_functiondef(p.oid) as function_definition
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
join pg_roles r on r.oid = p.proowner
where n.nspname = 'public'
  and p.prokind = 'f'
  and (
    (p.proname = 'is_active_admin' and pg_get_function_identity_arguments(p.oid) = '')
    or (p.proname = 'is_kini007_admin' and pg_get_function_identity_arguments(p.oid) = '')
    or (p.proname = 'kini007_review_membership_payment'
        and pg_get_function_identity_arguments(p.oid) = 'p_payment_id uuid, p_approve boolean')
  )
order by p.proname;
