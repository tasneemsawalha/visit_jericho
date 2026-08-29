-- Run once in Supabase SQL Editor before starting the updated API.
alter table public.guide_bookings
  add column if not exists end_time time,
  add column if not exists guide_confirmed_payment boolean not null default false;

alter table public.guide_profiles
  add column if not exists rating_count integer not null default 0,
  add column if not exists total_earnings numeric(12,2) not null default 0;

-- Prevent two active bookings for the same guide from overlapping.
-- PostgreSQL exclusion constraints need btree_gist.
create extension if not exists btree_gist;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'guide_bookings_no_active_overlap'
  ) then
    alter table public.guide_bookings
      add constraint guide_bookings_no_active_overlap
      exclude using gist (
        guide_id with =,
        booking_date with =,
        tsrange(
          booking_date + start_time,
          booking_date + end_time,
          '[)'
        ) with &&
      )
      where (booking_status in ('confirmed', 'in_progress') and end_time is not null);
  end if;
end $$;

create index if not exists guide_bookings_guide_date_idx
  on public.guide_bookings (guide_id, booking_date);
