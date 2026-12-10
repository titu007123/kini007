-- KINI007 Finance Foundation — Phase 1 staging smoke tests
-- Run ONLY after the draft migration has been reviewed and applied to a disposable
-- restored staging project. This script wraps all test data in a transaction and
-- rolls it back. Do not run against production.
--
-- The migration's finance.post_journal(uuid, uuid) function must be available.

begin;

do $$
declare
  v_entity uuid;
  v_period uuid;
  v_cash uuid;
  v_income uuid;
  v_source uuid;
  v_journal uuid;
  v_reversal uuid;
  v_fx_journal uuid;
  v_bad_fx_journal uuid;
  v_same_currency_journal uuid;
  v_precision_journal uuid;
  v_currency_mismatch_journal uuid;
  v_fx_reversal uuid;
  v_fx_original_split_test uuid;
  v_bad_fx_reversal uuid;
  v_unauthorized_journal uuid;
  v_closed_period_journal uuid;
  v_unvalidated_source_journal uuid;
  v_unvalidated_source uuid;
  v_actor uuid;
  v_count integer;
begin
  insert into finance.legal_entities (
    entity_code, legal_name, country_code, timezone, functional_currency
  ) values (
    'TEST-' || substr(gen_random_uuid()::text,1,8),
    'KINI007 Finance Staging Test Entity',
    'BD',
    'Asia/Dhaka',
    'BDT'
  ) returning id into v_entity;

  -- Use an existing Auth user so the finance.user_roles foreign key is valid.
  -- This temporary test role is rolled back with the transaction below.
  select u.id into v_actor
  from auth.users u
  order by u.created_at
  limit 1;

  if v_actor is null then
    raise exception 'No Auth user exists for the smoke test; create/use a test Auth user first';
  end if;

  insert into finance.user_roles (user_id, entity_id, role_code, is_active)
  values (v_actor, v_entity, 'accountant', true);

  insert into finance.accounting_periods (
    entity_id, period_code, starts_on, ends_on
  ) values (
    v_entity,
    'TEST-' || to_char(current_date,'YYYYMMDD'),
    current_date,
    current_date + 7
  ) returning id into v_period;

  insert into finance.chart_accounts (
    entity_id, account_code, account_name, account_type, normal_balance
  ) values (
    v_entity, '1000', 'Test Cash', 'asset', 'debit'
  ) returning id into v_cash;

  insert into finance.chart_accounts (
    entity_id, account_code, account_name, account_type, normal_balance
  ) values (
    v_entity, '4000', 'Test Income', 'income', 'credit'
  ) returning id into v_income;

  insert into finance.source_events (
    entity_id, source_module, source_record_type, source_record_id,
    event_type, idempotency_key, status
  ) values (
    v_entity, 'test', 'smoke_test', gen_random_uuid()::text,
    'test.post', 'test:' || gen_random_uuid()::text, 'validated'
  ) returning id into v_source;

  insert into finance.journals (
    entity_id, period_id, journal_number, transaction_date, posting_date,
    functional_currency, source_event_id, description, created_by
  ) values (
    v_entity, v_period, 'TEST-JRN-' || substr(gen_random_uuid()::text,1,8),
    current_date, current_date, 'BDT', v_source,
    'Phase 1 smoke test journal', v_actor
  ) returning id into v_journal;

  insert into finance.journal_lines (
    entity_id, journal_id, line_number, account_id,
    transaction_currency, functional_currency,
    transaction_debit, transaction_credit,
    functional_debit, functional_credit, fx_rate
  ) values
    (v_entity, v_journal, 1, v_cash, 'BDT', 'BDT', 100, 0, 100, 0, 1),
    (v_entity, v_journal, 2, v_income, 'BDT', 'BDT', 0, 100, 0, 100, 1);

  perform finance.post_journal(v_journal, v_actor);

  select count(*) into v_count
  from finance.journals
  where id = v_journal and status = 'posted' and posted_by = v_actor;
  if v_count <> 1 then
    raise exception 'FAIL: balanced journal did not post';
  end if;

  select count(*) into v_count
  from finance.source_events
  where id = v_source and status = 'posted';
  if v_count <> 1 then
    raise exception 'FAIL: source event was not marked posted';
  end if;

  -- Positive FX case: a BDT debit and USD credit balance after conversion
  -- to the entity's BDT functional currency (12,000 BDT = 100 USD x 120).
  insert into finance.journals (
    entity_id, period_id, journal_number, transaction_date, posting_date,
    functional_currency, description, created_by
  ) values (
    v_entity, v_period, 'TEST-FX-' || substr(gen_random_uuid()::text,1,8),
    current_date, current_date, 'BDT', 'Mixed-currency FX smoke test', v_actor
  ) returning id into v_fx_journal;

  insert into finance.journal_lines (
    entity_id, journal_id, line_number, account_id,
    transaction_currency, functional_currency,
    transaction_debit, transaction_credit,
    functional_debit, functional_credit, fx_rate, fx_source, fx_timestamp
  ) values
    (v_entity, v_fx_journal, 1, v_cash, 'BDT', 'BDT', 12000, 0, 12000, 0, 1,
     'smoke-test', pg_catalog.now()),
    (v_entity, v_fx_journal, 2, v_income, 'USD', 'BDT', 0, 100, 0, 12000, 120,
     'smoke-test', pg_catalog.now());

  perform finance.post_journal(v_fx_journal, v_actor);

  select count(*) into v_count
  from finance.journals
  where id = v_fx_journal and status = 'posted';
  if v_count <> 1 then
    raise exception 'FAIL: correctly converted mixed-currency journal did not post';
  end if;

  -- Negative FX case: incorrect functional amount must be rejected by the
  -- journal-line trigger before the journal can be posted.
  insert into finance.journals (
    entity_id, period_id, journal_number, transaction_date, posting_date,
    functional_currency, description, created_by
  ) values (
    v_entity, v_period, 'TEST-BAD-FX-' || substr(gen_random_uuid()::text,1,8),
    current_date, current_date, 'BDT', 'Invalid FX amount smoke test', v_actor
  ) returning id into v_bad_fx_journal;

  begin
    insert into finance.journal_lines (
      entity_id, journal_id, line_number, account_id,
      transaction_currency, functional_currency,
      transaction_debit, transaction_credit,
      functional_debit, functional_credit, fx_rate
    ) values (
      v_entity, v_bad_fx_journal, 1, v_income, 'USD', 'BDT',
      0, 100, 0, 11999.99, 120
    );
    raise exception 'FAIL: incorrect FX conversion was unexpectedly accepted';
  exception when raise_exception then
    if sqlerrm = 'FAIL: incorrect FX conversion was unexpectedly accepted' then
      raise;
    end if;
    if sqlerrm not like 'Functional credit must equal transaction credit multiplied by FX rate%' then
      raise;
    end if;
  end;

  -- Same-currency lines must use an FX rate of exactly 1.
  insert into finance.journals (
    entity_id, period_id, journal_number, transaction_date, posting_date,
    functional_currency, description, created_by
  ) values (
    v_entity, v_period, 'TEST-SAME-FX-' || substr(gen_random_uuid()::text,1,8),
    current_date, current_date, 'BDT', 'Same-currency FX rejection test', v_actor
  ) returning id into v_same_currency_journal;

  begin
    insert into finance.journal_lines (
      entity_id, journal_id, line_number, account_id,
      transaction_currency, functional_currency,
      transaction_debit, transaction_credit,
      functional_debit, functional_credit, fx_rate
    ) values (
      v_entity, v_same_currency_journal, 1, v_cash, 'BDT', 'BDT',
      1, 0, 1, 0, 1.01
    );
    raise exception 'FAIL: same-currency FX rate other than 1 was unexpectedly accepted';
  exception when raise_exception then
    if sqlerrm = 'FAIL: same-currency FX rate other than 1 was unexpectedly accepted' then raise; end if;
    if sqlerrm not like 'FX rate must equal 1 when transaction and functional currencies match%' then raise; end if;
  end;

  -- BDT transaction amounts cannot contain fractions smaller than one paisa.
  insert into finance.journals (
    entity_id, period_id, journal_number, transaction_date, posting_date,
    functional_currency, description, created_by
  ) values (
    v_entity, v_period, 'TEST-PRECISION-' || substr(gen_random_uuid()::text,1,8),
    current_date, current_date, 'BDT', 'Currency precision rejection test', v_actor
  ) returning id into v_precision_journal;

  begin
    insert into finance.journal_lines (
      entity_id, journal_id, line_number, account_id,
      transaction_currency, functional_currency,
      transaction_debit, transaction_credit,
      functional_debit, functional_credit, fx_rate
    ) values (
      v_entity, v_precision_journal, 1, v_cash, 'BDT', 'BDT',
      1.001, 0, 1.00, 0, 1
    );
    raise exception 'FAIL: excess transaction decimal places were unexpectedly accepted';
  exception when raise_exception then
    if sqlerrm = 'FAIL: excess transaction decimal places were unexpectedly accepted' then raise; end if;
    if sqlerrm not like 'Transaction amounts exceed the currency minor-unit precision%' then raise; end if;
  end;

  -- Every line must use the same functional currency as its journal header.
  insert into finance.journals (
    entity_id, period_id, journal_number, transaction_date, posting_date,
    functional_currency, description, created_by
  ) values (
    v_entity, v_period, 'TEST-CURRENCY-MISMATCH-' || substr(gen_random_uuid()::text,1,8),
    current_date, current_date, 'BDT', 'Functional currency mismatch test', v_actor
  ) returning id into v_currency_mismatch_journal;

  begin
    insert into finance.journal_lines (
      entity_id, journal_id, line_number, account_id,
      transaction_currency, functional_currency,
      transaction_debit, transaction_credit,
      functional_debit, functional_credit, fx_rate
    ) values (
      v_entity, v_currency_mismatch_journal, 1, v_cash, 'USD', 'USD',
      1, 0, 1, 0, 1
    );
    raise exception 'FAIL: journal line functional currency mismatch was unexpectedly accepted';
  exception when raise_exception then
    if sqlerrm = 'FAIL: journal line functional currency mismatch was unexpectedly accepted' then raise; end if;
    if sqlerrm not like 'Journal line entity and functional currency must match its journal%' then raise; end if;
  end;

  -- Exact reversal of a mixed-currency journal must also post.
  insert into finance.journals (
    entity_id, period_id, journal_number, transaction_date, posting_date,
    functional_currency, description, reversal_of_journal_id, created_by
  ) values (
    v_entity, v_period, 'TEST-FX-REV-' || substr(gen_random_uuid()::text,1,8),
    current_date, current_date, 'BDT', 'Mixed-currency FX reversal test',
    v_fx_journal, v_actor
  ) returning id into v_fx_reversal;

  insert into finance.journal_lines (
    entity_id, journal_id, line_number, account_id,
    transaction_currency, functional_currency,
    transaction_debit, transaction_credit,
    functional_debit, functional_credit, fx_rate, fx_source, fx_timestamp
  ) values
    (v_entity, v_fx_reversal, 1, v_cash, 'BDT', 'BDT', 0, 12000, 0, 12000, 1,
     'smoke-test-reversal', pg_catalog.now()),
    (v_entity, v_fx_reversal, 2, v_income, 'USD', 'BDT', 100, 0, 12000, 0, 120,
     'smoke-test-reversal', pg_catalog.now());

  perform finance.post_journal(v_fx_reversal, v_actor);

  select count(*) into v_count
  from finance.journals
  where id = v_fx_reversal and status = 'posted';
  if v_count <> 1 then
    raise exception 'FAIL: exact mixed-currency reversal did not post';
  end if;

  -- Negative reversal test: preserve aggregate amounts but split the USD
  -- reversal across two different FX rates. The FX-rate parity guard must reject it.
  insert into finance.journals (
    entity_id, period_id, journal_number, transaction_date, posting_date,
    functional_currency, description, created_by
  ) values (
    v_entity, v_period, 'TEST-FX-ORIG-SPLIT-' || substr(gen_random_uuid()::text,1,8),
    current_date, current_date, 'BDT', 'Original for FX-rate parity rejection test', v_actor
  ) returning id into v_fx_original_split_test;

  insert into finance.journal_lines (
    entity_id, journal_id, line_number, account_id,
    transaction_currency, functional_currency,
    transaction_debit, transaction_credit,
    functional_debit, functional_credit, fx_rate, fx_source, fx_timestamp
  ) values
    (v_entity, v_fx_original_split_test, 1, v_cash, 'BDT', 'BDT', 12000, 0, 12000, 0, 1,
     'smoke-test', pg_catalog.now()),
    (v_entity, v_fx_original_split_test, 2, v_income, 'USD', 'BDT', 0, 100, 0, 12000, 120,
     'smoke-test', pg_catalog.now());

  perform finance.post_journal(v_fx_original_split_test, v_actor);

  insert into finance.journals (
    entity_id, period_id, journal_number, transaction_date, posting_date,
    functional_currency, description, reversal_of_journal_id, created_by
  ) values (
    v_entity, v_period, 'TEST-FX-REV-BAD-' || substr(gen_random_uuid()::text,1,8),
    current_date, current_date, 'BDT', 'Invalid split-rate reversal attempt',
    v_fx_original_split_test, v_actor
  ) returning id into v_bad_fx_reversal;

  insert into finance.journal_lines (
    entity_id, journal_id, line_number, account_id,
    transaction_currency, functional_currency,
    transaction_debit, transaction_credit,
    functional_debit, functional_credit, fx_rate, fx_source, fx_timestamp
  ) values
    (v_entity, v_bad_fx_reversal, 1, v_cash, 'BDT', 'BDT', 0, 12000, 0, 12000, 1,
     'smoke-test-reversal', pg_catalog.now()),
    (v_entity, v_bad_fx_reversal, 2, v_income, 'USD', 'BDT', 50, 0, 5999.50, 0, 119.99,
     'smoke-test-reversal', pg_catalog.now()),
    (v_entity, v_bad_fx_reversal, 3, v_income, 'USD', 'BDT', 50, 0, 6000.50, 0, 120.01,
     'smoke-test-reversal', pg_catalog.now());

  begin
    perform finance.post_journal(v_bad_fx_reversal, v_actor);
    raise exception 'FAIL: split-rate reversal was unexpectedly accepted';
  exception when raise_exception then
    if sqlerrm = 'FAIL: split-rate reversal was unexpectedly accepted' then raise; end if;
    if sqlerrm not like 'Reversal lines must exactly mirror the original journal%' then raise; end if;
  end;

  -- Posting with an actor who has no active finance role must fail.
  insert into finance.journals (
    entity_id, period_id, journal_number, transaction_date, posting_date,
    functional_currency, description, created_by
  ) values (
    v_entity, v_period, 'TEST-UNAUTHORIZED-' || substr(gen_random_uuid()::text,1,8),
    current_date, current_date, 'BDT', 'Unauthorized posting actor test', v_actor
  ) returning id into v_unauthorized_journal;

  insert into finance.journal_lines (
    entity_id, journal_id, line_number, account_id,
    transaction_currency, functional_currency,
    transaction_debit, transaction_credit,
    functional_debit, functional_credit, fx_rate
  ) values
    (v_entity, v_unauthorized_journal, 1, v_cash, 'BDT', 'BDT', 10, 0, 10, 0, 1),
    (v_entity, v_unauthorized_journal, 2, v_income, 'BDT', 'BDT', 0, 10, 0, 10, 1);

  begin
    perform finance.post_journal(v_unauthorized_journal, gen_random_uuid());
    raise exception 'FAIL: unauthorized posting actor was unexpectedly accepted';
  exception when raise_exception then
    if sqlerrm = 'FAIL: unauthorized posting actor was unexpectedly accepted' then raise; end if;
    if sqlerrm not like 'Posting actor does not have an active finance posting role%' then raise; end if;
  end;

  -- A journal linked to a non-validated source event must not post.
  insert into finance.source_events (
    entity_id, source_module, source_record_type, source_record_id,
    event_type, idempotency_key, status
  ) values (
    v_entity, 'test', 'smoke_test', gen_random_uuid()::text,
    'test.unvalidated', 'test:' || gen_random_uuid()::text, 'received'
  ) returning id into v_unvalidated_source;

  insert into finance.journals (
    entity_id, period_id, journal_number, transaction_date, posting_date,
    functional_currency, source_event_id, description, created_by
  ) values (
    v_entity, v_period, 'TEST-SOURCE-STATE-' || substr(gen_random_uuid()::text,1,8),
    current_date, current_date, 'BDT', v_unvalidated_source,
    'Unvalidated source event rejection test', v_actor
  ) returning id into v_unvalidated_source_journal;

  insert into finance.journal_lines (
    entity_id, journal_id, line_number, account_id,
    transaction_currency, functional_currency,
    transaction_debit, transaction_credit,
    functional_debit, functional_credit, fx_rate
  ) values
    (v_entity, v_unvalidated_source_journal, 1, v_cash, 'BDT', 'BDT', 5, 0, 5, 0, 1),
    (v_entity, v_unvalidated_source_journal, 2, v_income, 'BDT', 'BDT', 0, 5, 0, 5, 1);

  begin
    perform finance.post_journal(v_unvalidated_source_journal, v_actor);
    raise exception 'FAIL: journal with an unvalidated source event was unexpectedly posted';
  exception when raise_exception then
    if sqlerrm = 'FAIL: journal with an unvalidated source event was unexpectedly posted' then raise; end if;
    if sqlerrm not like 'Source event must belong to the journal entity and be validated%' then raise; end if;
  end;

  -- A balanced journal must not post into a closed accounting period.
  insert into finance.journals (
    entity_id, period_id, journal_number, transaction_date, posting_date,
    functional_currency, description, created_by
  ) values (
    v_entity, v_period, 'TEST-CLOSED-PERIOD-' || substr(gen_random_uuid()::text,1,8),
    current_date, current_date, 'BDT', 'Closed period rejection test', v_actor
  ) returning id into v_closed_period_journal;

  insert into finance.journal_lines (
    entity_id, journal_id, line_number, account_id,
    transaction_currency, functional_currency,
    transaction_debit, transaction_credit,
    functional_debit, functional_credit, fx_rate
  ) values
    (v_entity, v_closed_period_journal, 1, v_cash, 'BDT', 'BDT', 20, 0, 20, 0, 1),
    (v_entity, v_closed_period_journal, 2, v_income, 'BDT', 'BDT', 0, 20, 0, 20, 1);

  update finance.accounting_periods set status = 'closed' where id = v_period;
  begin
    perform finance.post_journal(v_closed_period_journal, v_actor);
    raise exception 'FAIL: journal in a closed period was unexpectedly posted';
  exception when raise_exception then
    if sqlerrm = 'FAIL: journal in a closed period was unexpectedly posted' then raise; end if;
    if sqlerrm not like 'Journal posting date must belong to an open accounting period%' then raise; end if;
  end;
  update finance.accounting_periods set status = 'open' where id = v_period;

  -- Posted journal update must fail.
  begin
    update finance.journals set description = 'tampered'
    where id = v_journal;
    raise exception 'FAIL: posted journal update was unexpectedly allowed';
  exception when raise_exception then
    if sqlerrm = 'FAIL: posted journal update was unexpectedly allowed' then
      raise;
    end if;
    if sqlerrm not like 'Posted finance journals are immutable%' then
      raise;
    end if;
  end;

  -- Audit records must be append-only.
  begin
    update finance.audit_log
    set reason = 'tampered'
    where object_type = 'journal' and object_id = v_journal::text;
    raise exception 'FAIL: finance audit log update was unexpectedly allowed';
  exception when raise_exception then
    if sqlerrm = 'FAIL: finance audit log update was unexpectedly allowed' then raise; end if;
    if sqlerrm not like 'Finance audit log is append-only%' then raise; end if;
  end;

  -- Create an exact reversal and verify it posts.
  insert into finance.journals (
    entity_id, period_id, journal_number, transaction_date, posting_date,
    functional_currency, description, reversal_of_journal_id, created_by
  ) values (
    v_entity, v_period, 'TEST-REV-' || substr(gen_random_uuid()::text,1,8),
    current_date, current_date, 'BDT', 'Phase 1 smoke test reversal',
    v_journal, v_actor
  ) returning id into v_reversal;

  insert into finance.journal_lines (
    entity_id, journal_id, line_number, account_id,
    transaction_currency, functional_currency,
    transaction_debit, transaction_credit,
    functional_debit, functional_credit, fx_rate
  ) values
    (v_entity, v_reversal, 1, v_cash, 'BDT', 'BDT', 0, 100, 0, 100, 1),
    (v_entity, v_reversal, 2, v_income, 'BDT', 'BDT', 100, 0, 100, 0, 1);

  perform finance.post_journal(v_reversal, v_actor);

  select count(*) into v_count
  from finance.journals
  where id = v_reversal and status = 'posted';
  if v_count <> 1 then
    raise exception 'FAIL: exact reversal did not post';
  end if;

  -- A second reversal of the same original must be rejected.
  begin
    insert into finance.journals (
      entity_id, period_id, journal_number, transaction_date, posting_date,
      functional_currency, description, reversal_of_journal_id, created_by
    ) values (
      v_entity, v_period, 'TEST-REV-DUP-' || substr(gen_random_uuid()::text,1,8),
      current_date, current_date, 'BDT', 'Duplicate reversal attempt',
      v_journal, v_actor
    );
    raise exception 'FAIL: duplicate reversal was unexpectedly allowed';
  exception when unique_violation then
    null;
  end;

  raise notice 'PASS: balanced posting, source event state, mixed-currency FX posting and exact reversal, split-rate reversal rejection, unauthorized actor rejection, unvalidated source-event rejection, closed-period rejection, audit-log append-only guard, invalid FX rejection, same-currency FX guard, currency precision guard, functional-currency consistency, immutability, exact BDT reversal, and duplicate reversal guard';
end;
$$;

rollback;
