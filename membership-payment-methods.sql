-- KINI007 Membership Payment Methods (additive; does not change plans or prices)
create table if not exists public.kini007_payment_accounts (
  id uuid primary key default gen_random_uuid(),
  account_type text not null check (account_type in ('bank','bkash','nagad','rocket','other')),
  display_name text not null,
  bank_name text,
  account_holder_name text,
  account_number text not null,
  branch_name text,
  routing_number text,
  instructions text,
  qr_image_url text,
  is_active boolean not null default true,
  sort_order integer not null default 100,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists kini007_payment_accounts_active_idx
  on public.kini007_payment_accounts(is_active, sort_order);
alter table public.kini007_payment_accounts enable row level security;
drop policy if exists "Authenticated users can view active KINI007 payment accounts" on public.kini007_payment_accounts;
create policy "Authenticated users can view active KINI007 payment accounts"
on public.kini007_payment_accounts for select to authenticated
using (is_active = true or public.is_kini007_admin());
drop policy if exists "KINI007 admins manage payment accounts" on public.kini007_payment_accounts;
create policy "KINI007 admins manage payment accounts"
on public.kini007_payment_accounts for all to authenticated
using (public.is_kini007_admin()) with check (public.is_kini007_admin());

alter table public.kini007_membership_payments
  add column if not exists payment_account_id uuid
    references public.kini007_payment_accounts(id) on delete set null,
  add column if not exists payment_account_snapshot jsonb;

-- Keep a snapshot of the selected destination with each new manual payment.
create or replace function public.kini007_snapshot_payment_account()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare acct public.kini007_payment_accounts%rowtype;
begin
  if new.payment_account_id is null then
    raise exception 'Select an active KINI007 payment account.';
  end if;
  select * into acct from public.kini007_payment_accounts
    where id = new.payment_account_id and is_active = true;
  if not found then
    raise exception 'Selected payment account is unavailable. Refresh and choose another account.';
  end if;
  new.payment_account_snapshot := jsonb_build_object(
    'account_type', acct.account_type, 'display_name', acct.display_name,
    'bank_name', acct.bank_name, 'account_holder_name', acct.account_holder_name,
    'account_number', acct.account_number, 'branch_name', acct.branch_name,
    'routing_number', acct.routing_number, 'instructions', acct.instructions
  );
  return new;
end;
$$;
drop trigger if exists kini007_snapshot_payment_account_trg on public.kini007_membership_payments;
create trigger kini007_snapshot_payment_account_trg
before insert on public.kini007_membership_payments
for each row execute function public.kini007_snapshot_payment_account();

comment on table public.kini007_payment_accounts is
'Admin-managed destinations for manual KINI007 seller membership payments. Add at least five bank rows in the Admin UI; more are allowed.';
