-- KINI007 Finance Foundation — STAGING REVIEW BUNDLE
-- Single transaction: foundation plus the latest hardening migration.
-- Intended only for the restored STAGING project, after owner/accountant review.
-- Never run this in Production. Existing commerce and membership tables are not altered.
-- FX convention: fx_rate is functional-currency units per one transaction-currency unit.
begin;

-- KINI007 Finance Foundation — Phase 1 (additive, draft migration)
-- IMPORTANT:
-- 1) This migration is NOT approved for production execution until Gate 0 is cleared.
-- 2) Run first in a restored staging project and review with the project owner/accountant.
-- 3) It creates a separate finance schema; it does not alter commerce/membership tables.
-- 4) No existing membership prices, plans, seller commission rules, or product rows are changed.
-- 5) No live gateway credentials or payment provider integrations are created here.


create schema if not exists finance;
revoke all on schema finance from public, anon, authenticated;
grant usage on schema finance to service_role;

-- Future finance functions created by this migration owner must not inherit PUBLIC EXECUTE.
alter default privileges in schema finance revoke execute on functions from public;

create table if not exists finance.currencies (
  currency_code char(3) primary key,
  currency_name text not null,
  minor_units smallint not null default 2 check (minor_units between 0 and 4),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

insert into finance.currencies (currency_code, currency_name, minor_units)
values ('BDT', 'Bangladeshi Taka', 2), ('USD', 'United States Dollar', 2)
on conflict (currency_code) do nothing;

create table if not exists finance.legal_entities (
  id uuid primary key default gen_random_uuid(),
  entity_code text not null unique,
  legal_name text not null,
  country_code char(2) not null,
  timezone text not null,
  functional_currency char(3) not null references finance.currencies(currency_code),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint finance_legal_entities_code_nonempty check (length(trim(entity_code)) > 0),
  constraint finance_legal_entities_name_nonempty check (length(trim(legal_name)) > 0)
);

create table if not exists finance.chart_accounts (
  id uuid primary key default gen_random_uuid(),
  entity_id uuid not null references finance.legal_entities(id),
  account_code text not null,
  account_name text not null,
  account_type text not null check (account_type in ('asset','liability','equity','income','expense')),
  normal_balance text not null check (normal_balance in ('debit','credit')),
  parent_account_id uuid,
  description text,
  is_control_account boolean not null default false,
  allow_manual_posting boolean not null default true,
  is_active boolean not null default true,
  effective_from date not null default current_date,
  effective_to date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint finance_chart_accounts_code_unique unique (entity_id, account_code),
  constraint finance_chart_accounts_entity_id_unique unique (entity_id, id),
  constraint finance_chart_accounts_parent_same_entity_fk
    foreign key (entity_id, parent_account_id)
    references finance.chart_accounts(entity_id, id),
  constraint finance_chart_accounts_dates_check
    check (effective_to is null or effective_to >= effective_from),
  constraint finance_chart_accounts_name_nonempty check (length(trim(account_name)) > 0)
);

create table if not exists finance.accounting_periods (
  id uuid primary key default gen_random_uuid(),
  entity_id uuid not null references finance.legal_entities(id),
  period_code text not null,
  starts_on date not null,
  ends_on date not null,
  status text not null default 'open' check (status in ('open','soft_closed','closed')),
  closed_at timestamptz,
  closed_by uuid,
  created_at timestamptz not null default now(),
  constraint finance_periods_entity_code_unique unique (entity_id, period_code),
  constraint finance_periods_entity_id_unique unique (entity_id, id),
  constraint finance_periods_entity_dates_unique unique (entity_id, starts_on, ends_on),
  constraint finance_periods_dates_check check (ends_on >= starts_on)
);

create table if not exists finance.source_events (
  id uuid primary key default gen_random_uuid(),
  entity_id uuid not null references finance.legal_entities(id),
  source_module text not null,
  source_record_type text not null,
  source_record_id text not null,
  event_type text not null,
  event_version integer not null default 1 check (event_version > 0),
  idempotency_key text not null,
  status text not null default 'received'
    check (status in ('received','validated','posted','ignored','failed')),
  payload_hash text,
  metadata jsonb not null default '{}'::jsonb,
  received_at timestamptz not null default now(),
  processed_at timestamptz,
  error_code text,
  retry_count integer not null default 0 check (retry_count >= 0),
  constraint finance_source_events_idempotency_unique unique (entity_id, idempotency_key),
  constraint finance_source_events_version_unique
    unique (entity_id, source_module, source_record_type, source_record_id, event_type, event_version)
);

create table if not exists finance.journals (
  id uuid primary key default gen_random_uuid(),
  entity_id uuid not null references finance.legal_entities(id),
  period_id uuid not null,
  journal_number text not null,
  transaction_date date not null,
  posting_date date not null,
  functional_currency char(3) not null references finance.currencies(currency_code),
  source_event_id uuid unique references finance.source_events(id),
  source_module text,
  source_record_type text,
  source_record_id text,
  description text not null,
  external_reference text,
  status text not null default 'draft' check (status in ('draft','posted','void')),
  reversal_of_journal_id uuid,
  created_by uuid,
  posted_by uuid,
  posted_at timestamptz,
  created_at timestamptz not null default now(),
  constraint finance_journals_entity_number_unique unique (entity_id, journal_number),
  constraint finance_journals_entity_id_unique unique (entity_id, id),
  constraint finance_journals_period_same_entity_fk
    foreign key (entity_id, period_id) references finance.accounting_periods(entity_id, id),
  constraint finance_journals_reversal_same_entity_fk
    foreign key (entity_id, reversal_of_journal_id) references finance.journals(entity_id, id),
  constraint finance_journals_not_self_reversal
    check (reversal_of_journal_id is null or reversal_of_journal_id <> id),
  constraint finance_journals_posted_metadata_check
    check (status <> 'posted' or (posted_at is not null and posted_by is not null)),
  constraint finance_journals_description_nonempty check (length(trim(description)) > 0)
);

create unique index if not exists finance_journals_one_reversal_per_original_uidx
  on finance.journals (reversal_of_journal_id)
  where reversal_of_journal_id is not null;

create index if not exists finance_journals_entity_posting_date_idx
  on finance.journals (entity_id, posting_date desc);

create index if not exists finance_source_events_status_received_idx
  on finance.source_events (entity_id, status, received_at desc);

create table if not exists finance.journal_lines (
  id uuid primary key default gen_random_uuid(),
  entity_id uuid not null,
  journal_id uuid not null,
  line_number integer not null check (line_number > 0),
  account_id uuid not null,
  transaction_currency char(3) not null references finance.currencies(currency_code),
  functional_currency char(3) not null references finance.currencies(currency_code),
  transaction_debit numeric(24,8) not null default 0 check (transaction_debit >= 0),
  transaction_credit numeric(24,8) not null default 0 check (transaction_credit >= 0),
  functional_debit numeric(24,8) not null default 0 check (functional_debit >= 0),
  functional_credit numeric(24,8) not null default 0 check (functional_credit >= 0),
  fx_rate numeric(24,12) not null default 1 check (fx_rate > 0),
  fx_source text,
  fx_timestamp timestamptz,
  counterparty_id uuid,
  tax_code text,
  dimensions jsonb not null default '{}'::jsonb,
  memo text,
  created_at timestamptz not null default now(),
  constraint finance_journal_lines_number_unique unique (journal_id, line_number),
  constraint finance_journal_lines_entity_journal_fk
    foreign key (entity_id, journal_id) references finance.journals(entity_id, id),
  constraint finance_journal_lines_entity_account_fk
    foreign key (entity_id, account_id) references finance.chart_accounts(entity_id, id),
  constraint finance_journal_lines_one_sided_transaction_check
    check (
      (transaction_debit > 0 and transaction_credit = 0) or
      (transaction_credit > 0 and transaction_debit = 0)
    ),
  constraint finance_journal_lines_one_sided_functional_check
    check (
      (functional_debit > 0 and functional_credit = 0) or
      (functional_credit > 0 and functional_debit = 0)
    )
);

create index if not exists finance_journal_lines_account_idx
  on finance.journal_lines (entity_id, account_id, journal_id);

create table if not exists finance.audit_log (
  id bigint generated always as identity primary key,
  entity_id uuid references finance.legal_entities(id),
  actor_user_id uuid,
  actor_role text,
  action text not null,
  object_type text not null,
  object_id text,
  reason text,
  request_id text,
  occurred_at timestamptz not null default now(),
  metadata jsonb not null default '{}'::jsonb
);

create table if not exists finance.user_roles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete restrict,
  entity_id uuid not null references finance.legal_entities(id),
  role_code text not null check (
    role_code in ('finance_viewer','accountant','finance_manager','payment_operator','auditor','super_admin')
  ),
  is_active boolean not null default true,
  granted_at timestamptz not null default now(),
  granted_by uuid,
  constraint finance_user_roles_unique unique (user_id, entity_id, role_code)
);

-- Immutability: posted journals and their lines cannot be edited or deleted.
create or replace function finance.guard_journal_header_mutation()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    if old.status = 'posted' then
      raise exception 'Posted finance journals cannot be deleted; create a reversal journal';
    end if;
    return old;
  end if;

  if old.status = 'posted' then
    raise exception 'Posted finance journals are immutable; create a reversal journal';
  end if;

  return new;
end;
$$;

drop trigger if exists finance_journal_header_immutable_trg on finance.journals;
create trigger finance_journal_header_immutable_trg
before update or delete on finance.journals
for each row execute function finance.guard_journal_header_mutation();

create or replace function finance.guard_journal_line_mutation()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_journal_id uuid;
  v_status text;
begin
  if tg_op = 'UPDATE' then
    perform 1 from finance.journals j
    where j.id = old.journal_id and j.status = 'draft'
    for update;
    if not found then
      raise exception 'Original journal lines can only be changed while the journal is draft';
    end if;
  end if;

  v_journal_id := case when tg_op = 'DELETE' then old.journal_id else new.journal_id end;
  select j.status into v_status
  from finance.journals j
  where j.id = v_journal_id
  for update;

  if v_status is null then
    raise exception 'Journal not found';
  end if;
  if v_status <> 'draft' then
    raise exception 'Journal lines can only be changed while the journal is draft';
  end if;

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

drop trigger if exists finance_journal_line_immutable_trg on finance.journal_lines;
create trigger finance_journal_line_immutable_trg
before insert or update or delete on finance.journal_lines
for each row execute function finance.guard_journal_line_mutation();

create or replace function finance.guard_audit_log_append_only()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'Finance audit log is append-only';
end;
$$;

drop trigger if exists finance_audit_log_append_only_trg on finance.audit_log;
create trigger finance_audit_log_append_only_trg
before update or delete on finance.audit_log
for each row execute function finance.guard_audit_log_append_only();

-- Posting is restricted to trusted server-side code/service_role.
-- It validates open period, functional-currency balance, currency metadata and reversal parity.
-- p_posted_by must be supplied by the trusted server after it authenticates the initiating admin.
create or replace function finance.post_journal(p_journal_id uuid, p_posted_by uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_journal finance.journals%rowtype;
  v_line_count integer;
  v_debit numeric(30,8);
  v_credit numeric(30,8);
  v_period_status text;
  v_entity_currency char(3);
begin
  select * into v_journal
  from finance.journals
  where id = p_journal_id
  for update;

  if not found then raise exception 'Journal not found'; end if;
  if v_journal.status <> 'draft' then raise exception 'Only draft journals can be posted'; end if;
  if p_posted_by is null then raise exception 'A verified posting actor is required'; end if;

  select e.functional_currency into v_entity_currency
  from finance.legal_entities e
  where e.id = v_journal.entity_id
    and e.is_active = true;

  if v_entity_currency is null then
    raise exception 'Active legal entity not found';
  end if;
  if v_journal.functional_currency <> v_entity_currency then
    raise exception 'Journal functional currency must match the legal entity functional currency';
  end if;

  select p.status into v_period_status
  from finance.accounting_periods p
  where p.id = v_journal.period_id
    and p.entity_id = v_journal.entity_id
    and v_journal.posting_date between p.starts_on and p.ends_on
  for share;

  if v_period_status is distinct from 'open' then
    raise exception 'Journal posting date must belong to an open accounting period';
  end if;

  select count(*) into v_line_count
  from finance.journal_lines l
  where l.journal_id = p_journal_id;

  if v_line_count < 2 then raise exception 'A journal requires at least two lines'; end if;

  select coalesce(sum(functional_debit),0), coalesce(sum(functional_credit),0)
  into v_debit, v_credit
  from finance.journal_lines
  where journal_id = p_journal_id;

  if v_debit <> v_credit then
    raise exception 'Functional currency journal is not balanced: debit %, credit %', v_debit, v_credit;
  end if;

  if exists (
    select 1
    from finance.journal_lines l
    join finance.chart_accounts a
      on a.id = l.account_id and a.entity_id = l.entity_id
    where l.journal_id = p_journal_id
      and (
        l.functional_currency <> v_journal.functional_currency
        or a.is_active is not true
        or v_journal.posting_date < a.effective_from
        or (a.effective_to is not null and v_journal.posting_date > a.effective_to)
      )
  ) then
    raise exception 'Journal line has an inactive, out-of-date, or currency-inconsistent account';
  end if;

  if v_journal.reversal_of_journal_id is not null then
    if not exists (
      select 1 from finance.journals original
      where original.id = v_journal.reversal_of_journal_id
        and original.entity_id = v_journal.entity_id
        and original.status = 'posted'
    ) then
      raise exception 'A reversal must reference an existing posted journal in the same entity';
    end if;

    if exists (
      with original_lines as (
        select account_id, transaction_currency, fx_rate,
          sum(transaction_debit) as debit, sum(transaction_credit) as credit,
          sum(functional_debit) as f_debit, sum(functional_credit) as f_credit
        from finance.journal_lines
        where journal_id = v_journal.reversal_of_journal_id
        group by account_id, transaction_currency, fx_rate
      ),
      reversal_lines as (
        select account_id, transaction_currency, fx_rate,
          sum(transaction_debit) as debit, sum(transaction_credit) as credit,
          sum(functional_debit) as f_debit, sum(functional_credit) as f_credit
        from finance.journal_lines
        where journal_id = p_journal_id
        group by account_id, transaction_currency, fx_rate
      )
      select 1
      from original_lines o
      full join reversal_lines r
        on r.account_id = o.account_id
       and r.transaction_currency = o.transaction_currency
       and r.fx_rate = o.fx_rate
      where coalesce(r.debit,0) <> coalesce(o.credit,0)
         or coalesce(r.credit,0) <> coalesce(o.debit,0)
         or coalesce(r.f_debit,0) <> coalesce(o.f_credit,0)
         or coalesce(r.f_credit,0) <> coalesce(o.f_debit,0)
    ) then
      raise exception 'Reversal lines must exactly mirror the original journal with debit and credit swapped';
    end if;
  end if;

  update finance.journals
  set status = 'posted',
      posted_at = now(),
      posted_by = p_posted_by
  where id = p_journal_id;

  if v_journal.source_event_id is not null then
    update finance.source_events
    set status = 'posted',
        processed_at = now(),
        error_code = null
    where id = v_journal.source_event_id;
  end if;

  insert into finance.audit_log (
    entity_id, actor_user_id, actor_role, action,
    object_type, object_id, reason, metadata
  ) values (
    v_journal.entity_id, p_posted_by, 'finance_poster', 'journal.posted',
    'journal', p_journal_id::text, 'Validated journal posting',
    jsonb_build_object(
      'journal_number', v_journal.journal_number,
      'posting_date', v_journal.posting_date,
      'source_event_id', v_journal.source_event_id
    )
  );
end;
$$;

-- Private by default. No browser role receives access to finance data.
alter table finance.currencies enable row level security;
alter table finance.legal_entities enable row level security;
alter table finance.chart_accounts enable row level security;
alter table finance.accounting_periods enable row level security;
alter table finance.source_events enable row level security;
alter table finance.journals enable row level security;
alter table finance.journal_lines enable row level security;
alter table finance.audit_log enable row level security;
alter table finance.user_roles enable row level security;

alter table finance.currencies force row level security;
alter table finance.legal_entities force row level security;
alter table finance.chart_accounts force row level security;
alter table finance.accounting_periods force row level security;
alter table finance.source_events force row level security;
alter table finance.journals force row level security;
alter table finance.journal_lines force row level security;
alter table finance.audit_log force row level security;
alter table finance.user_roles force row level security;

revoke all on all tables in schema finance from public, anon, authenticated;
revoke all on all sequences in schema finance from public, anon, authenticated;
revoke all on all functions in schema finance from public, anon, authenticated;

-- No direct UPDATE privilege on journals or journal_lines:
-- journal posting must pass through the validated SECURITY DEFINER posting function.
grant select, insert, delete on finance.journals to service_role;
grant select, insert, delete on finance.journal_lines to service_role;
grant select, insert, update, delete on finance.currencies to service_role;
grant select, insert, update, delete on finance.legal_entities to service_role;
grant select, insert, update, delete on finance.chart_accounts to service_role;
grant select, insert, update, delete on finance.accounting_periods to service_role;
grant select, insert, update, delete on finance.source_events to service_role;
grant select, insert on finance.audit_log to service_role;
grant select, insert, update, delete on finance.user_roles to service_role;
grant usage, select on all sequences in schema finance to service_role;
grant execute on function finance.post_journal(uuid, uuid) to service_role;

-- Hardening is applied before the transaction commits.
-- KINI007 Finance Foundation hardening
-- Companion migration for 20261204000100_finance_foundation_draft.sql
-- Apply only after the foundation migration has been reviewed and tested in staging.
-- This migration does not touch commerce, membership, seller, or production data.


create or replace function finance.guard_journal_header_mutation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor_authorized boolean;
begin
  if tg_op = 'INSERT' then
    if new.status <> 'draft' then
      raise exception 'New finance journals must start as draft';
    end if;
    if new.posted_at is not null or new.posted_by is not null then
      raise exception 'Draft journals cannot contain posting metadata';
    end if;
    return new;
  end if;

  if tg_op = 'DELETE' then
    if old.status = 'posted' then
      raise exception 'Posted finance journals cannot be deleted; create a reversal journal';
    end if;
    return old;
  end if;

  if old.status = 'posted' then
    raise exception 'Posted finance journals are immutable; create a reversal journal';
  end if;

  if new.status = 'draft'
     and (new.posted_at is not null or new.posted_by is not null) then
    raise exception 'Draft journals cannot contain posting metadata';
  end if;

  if old.status = 'draft' and new.status = 'posted' then
    if new.posted_at is null or new.posted_by is null then
      raise exception 'Posting metadata is required';
    end if;

    select exists (
      select 1
      from finance.user_roles ur
      where ur.user_id = new.posted_by
        and ur.entity_id = new.entity_id
        and ur.is_active = true
        and ur.role_code in ('accountant', 'finance_manager', 'super_admin')
    ) into v_actor_authorized;

    if not v_actor_authorized then
      raise exception 'Posting actor does not have an active finance posting role for this entity';
    end if;
  elsif new.status <> old.status then
    if not (old.status = 'draft' and new.status = 'void') then
      raise exception 'Invalid finance journal status transition';
    end if;
    if new.posted_at is not null or new.posted_by is not null then
      raise exception 'Unposted journals cannot contain posting metadata';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists finance_journal_header_immutable_trg on finance.journals;
create trigger finance_journal_header_immutable_trg
before insert or update or delete on finance.journals
for each row execute function finance.guard_journal_header_mutation();

-- Validate each journal line against the recorded FX rate and lock its journal.
-- FX convention: fx_rate = functional-currency units per one transaction-currency unit.
-- We balance the journal in functional currency; mixed-currency journals are not
-- required to balance independently by transaction currency.
create or replace function finance.guard_journal_line_mutation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_journal_id uuid;
  v_journal finance.journals%rowtype;
  v_tx_minor smallint;
  v_fn_minor smallint;
  v_tx_active boolean;
  v_fn_active boolean;
  v_expected numeric;
begin
  if tg_op = 'UPDATE' then
    if new.journal_id <> old.journal_id or new.entity_id <> old.entity_id then
      raise exception 'A journal line cannot be moved to another journal or entity';
    end if;
    v_journal_id := old.journal_id;
  elsif tg_op = 'DELETE' then
    v_journal_id := old.journal_id;
  else
    v_journal_id := new.journal_id;
  end if;

  select * into v_journal
  from finance.journals j
  where j.id = v_journal_id
  for update;

  if not found or v_journal.status <> 'draft' then
    raise exception 'Journal lines can only be changed while the journal is draft';
  end if;

  if tg_op = 'DELETE' then
    return old;
  end if;

  if new.entity_id <> v_journal.entity_id
     or new.functional_currency <> v_journal.functional_currency then
    raise exception 'Journal line entity and functional currency must match its journal';
  end if;

  select minor_units, is_active into v_tx_minor, v_tx_active
  from finance.currencies where currency_code = new.transaction_currency;
  if not found or v_tx_active is not true then
    raise exception 'Transaction currency is missing or inactive';
  end if;

  select minor_units, is_active into v_fn_minor, v_fn_active
  from finance.currencies where currency_code = new.functional_currency;
  if not found or v_fn_active is not true then
    raise exception 'Functional currency is missing or inactive';
  end if;

  if new.transaction_debit <> round(new.transaction_debit, v_tx_minor)
     or new.transaction_credit <> round(new.transaction_credit, v_tx_minor) then
    raise exception 'Transaction amounts exceed the currency minor-unit precision';
  end if;

  if new.transaction_currency = new.functional_currency and new.fx_rate <> 1 then
    raise exception 'FX rate must equal 1 when transaction and functional currencies match';
  end if;

  if new.transaction_debit > 0 then
    v_expected := round(new.transaction_debit * new.fx_rate, v_fn_minor);
    if new.functional_debit <> v_expected or new.functional_credit <> 0 then
      raise exception 'Functional debit must equal transaction debit multiplied by FX rate and rounded to currency precision';
    end if;
  else
    v_expected := round(new.transaction_credit * new.fx_rate, v_fn_minor);
    if new.functional_credit <> v_expected or new.functional_debit <> 0 then
      raise exception 'Functional credit must equal transaction credit multiplied by FX rate and rounded to currency precision';
    end if;
  end if;

  return new;
end;
$function$;

drop trigger if exists finance_journal_line_immutable_trg on finance.journal_lines;
create trigger finance_journal_line_immutable_trg
before insert or update or delete on finance.journal_lines
for each row execute function finance.guard_journal_line_mutation();

-- Posting actor must have an active posting role; the service key remains server-only.
create or replace function finance.post_journal(p_journal_id uuid, p_posted_by uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_journal finance.journals%rowtype;
  v_line_count integer;
  v_debit numeric(30,8);
  v_credit numeric(30,8);
  v_period_status text;
  v_entity_currency char(3);
begin
  select * into v_journal
  from finance.journals where id = p_journal_id for update;
  if not found then raise exception 'Journal not found'; end if;
  if v_journal.status <> 'draft' then raise exception 'Only draft journals can be posted'; end if;
  if p_posted_by is null then raise exception 'A verified posting actor is required'; end if;

  if not exists (
    select 1 from finance.user_roles ur
    where ur.user_id = p_posted_by
      and ur.entity_id = v_journal.entity_id
      and ur.is_active
      and ur.role_code in ('accountant','finance_manager','super_admin')
  ) then
    raise exception 'Posting actor does not have an active finance posting role';
  end if;

  select e.functional_currency into v_entity_currency
  from finance.legal_entities e
  where e.id = v_journal.entity_id and e.is_active;
  if v_entity_currency is null or v_journal.functional_currency <> v_entity_currency then
    raise exception 'Journal functional currency must match the active legal entity';
  end if;

  -- A source event may be posted only by its own legal entity and only after validation.
  if v_journal.source_event_id is not null and not exists (
    select 1
    from finance.source_events se
    where se.id = v_journal.source_event_id
      and se.entity_id = v_journal.entity_id
      and se.status = 'validated'
  ) then
    raise exception 'Source event must belong to the journal entity and be validated before posting';
  end if;

  select p.status into v_period_status
  from finance.accounting_periods p
  where p.id = v_journal.period_id
    and p.entity_id = v_journal.entity_id
    and v_journal.posting_date between p.starts_on and p.ends_on
  for share;
  if v_period_status is distinct from 'open' then
    raise exception 'Journal posting date must belong to an open accounting period';
  end if;

  select count(*) into v_line_count
  from finance.journal_lines where journal_id = p_journal_id;
  if v_line_count < 2 then raise exception 'A journal requires at least two lines'; end if;

  select coalesce(sum(functional_debit),0), coalesce(sum(functional_credit),0)
  into v_debit, v_credit
  from finance.journal_lines where journal_id = p_journal_id;
  if v_debit <> v_credit then
    raise exception 'Functional currency journal is not balanced: debit %, credit %', v_debit, v_credit;
  end if;

  if exists (
    select 1
    from finance.journal_lines l
    join finance.chart_accounts a on a.id = l.account_id and a.entity_id = l.entity_id
    left join finance.currencies tx on tx.currency_code = l.transaction_currency
    left join finance.currencies fn on fn.currency_code = l.functional_currency
    where l.journal_id = p_journal_id
      and (
        l.entity_id <> v_journal.entity_id
        or l.functional_currency <> v_journal.functional_currency
        or tx.is_active is not true
        or fn.is_active is not true
        or a.is_active is not true
        or v_journal.posting_date < a.effective_from
        or (a.effective_to is not null and v_journal.posting_date > a.effective_to)
        or (v_journal.source_event_id is null and a.allow_manual_posting is not true)
      )
  ) then
    raise exception 'Journal contains an inactive currency, mismatched entity/currency, or inactive, out-of-date, or non-postable account';
  end if;

  if v_journal.reversal_of_journal_id is not null then
    if not exists (
      select 1 from finance.journals original
      where original.id = v_journal.reversal_of_journal_id
        and original.entity_id = v_journal.entity_id
        and original.status = 'posted'
    ) then
      raise exception 'A reversal must reference an existing posted journal in the same entity';
    end if;
    if exists (
      with original_lines as (
        select account_id, transaction_currency, fx_rate,
          sum(transaction_debit) debit, sum(transaction_credit) credit,
          sum(functional_debit) f_debit, sum(functional_credit) f_credit
        from finance.journal_lines
        where journal_id = v_journal.reversal_of_journal_id
        group by account_id, transaction_currency, fx_rate
      ),
      reversal_lines as (
        select account_id, transaction_currency, fx_rate,
          sum(transaction_debit) debit, sum(transaction_credit) credit,
          sum(functional_debit) f_debit, sum(functional_credit) f_credit
        from finance.journal_lines where journal_id = p_journal_id
        group by account_id, transaction_currency, fx_rate
      )
      select 1 from original_lines o
      full join reversal_lines r
        on r.account_id = o.account_id and r.transaction_currency = o.transaction_currency
       and r.fx_rate = o.fx_rate
      where coalesce(r.debit,0) <> coalesce(o.credit,0)
         or coalesce(r.credit,0) <> coalesce(o.debit,0)
         or coalesce(r.f_debit,0) <> coalesce(o.f_credit,0)
         or coalesce(r.f_credit,0) <> coalesce(o.f_debit,0)
    ) then
      raise exception 'Reversal lines must exactly mirror the original journal with debit and credit swapped';
    end if;
  end if;

  update finance.journals
  set status = 'posted', posted_at = now(), posted_by = p_posted_by
  where id = p_journal_id;

  if v_journal.source_event_id is not null then
    update finance.source_events
    set status = 'posted', processed_at = now(), error_code = null
    where id = v_journal.source_event_id;
  end if;

  insert into finance.audit_log (
    entity_id, actor_user_id, actor_role, action, object_type, object_id, reason, metadata
  ) values (
    v_journal.entity_id, p_posted_by, 'finance_poster', 'journal.posted',
    'journal', p_journal_id::text, 'Validated journal posting',
    jsonb_build_object('journal_number', v_journal.journal_number,
      'posting_date', v_journal.posting_date, 'source_event_id', v_journal.source_event_id)
  );
end;
$function$;

-- Keep the posting RPC unavailable to browser-facing roles.
revoke all on function finance.post_journal(uuid, uuid) from public, anon, authenticated;
grant execute on function finance.post_journal(uuid, uuid) to service_role;

commit;
