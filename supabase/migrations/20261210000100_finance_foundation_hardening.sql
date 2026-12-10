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

-- Keep the posting RPC unavailable to browser-facing roles.
revoke all on function finance.post_journal(uuid, uuid) from public, anon, authenticated;
grant execute on function finance.post_journal(uuid, uuid) to service_role;

commit;
