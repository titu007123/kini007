-- Add a reference that is shared with Involve Asia as aff_sub.
-- Existing click rows are preserved; historical click_ref values remain NULL.
alter table public.affiliate_clicks
  add column if not exists click_ref text;

create index if not exists affiliate_clicks_click_ref_idx
  on public.affiliate_clicks (click_ref)
  where click_ref is not null;
