-- KINI007 Finance Foundation hardening
-- Companion migration for 20261204000100_finance_foundation_draft.sql
-- Apply only after the foundation migration has been reviewed and tested in staging.
-- This migration does not touch commerce, membership, seller, or production data.

begin;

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
    where l.journal_id = p_journal_id
      and (a.is_active is not true
        or v_journal.posting_date < a.effective_from
        or (a.effective_to is not null and v_journal.posting_date > a.effective_to)
        or (v_journal.source_event_id is null and a.allow_manual_posting is not true))
  ) then
    raise exception 'Journal contains an inactive, out-of-date, or non-postable account';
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
        select account_id, transaction_currency,
          sum(transaction_debit) debit, sum(transaction_credit) credit,
          sum(functional_debit) f_debit, sum(functional_credit) f_credit
        from finance.journal_lines
        where journal_id = v_journal.reversal_of_journal_id
        group by account_id, transaction_currency
      ),
      reversal_lines as (
        select account_id, transaction_currency,
          sum(transaction_debit) debit, sum(transaction_credit) credit,
          sum(functional_debit) f_debit, sum(functional_credit) f_credit
        from finance.journal_lines where journal_id = p_journal_id
        group by account_id, transaction_currency
      )
      select 1 from original_lines o
      full join reversal_lines r
        on r.account_id = o.account_id and r.transaction_currency = o.transaction_currency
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
