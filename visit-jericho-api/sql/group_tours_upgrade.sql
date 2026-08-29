-- Group tour production upgrade. Safe to run more than once.
create extension if not exists pgcrypto;

create table if not exists public.guide_group_tours (
  id uuid primary key default gen_random_uuid(),
  guide_id uuid not null references public.guide_profiles(id) on delete cascade,
  title text not null,
  description text,
  plan text[] not null default '{}',
  tour_date date not null,
  start_time time not null,
  end_time time not null,
  meeting_point text not null,
  language text not null,
  price_per_person numeric(10,2) not null default 0,
  max_participants integer not null default 5,
  status text not null default 'open',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.guide_group_tours
  add column if not exists plan text[] not null default '{}',
  add column if not exists updated_at timestamptz not null default now();

alter table public.guide_group_tours drop constraint if exists group_tours_capacity_check;
alter table public.guide_group_tours add constraint group_tours_capacity_check
  check (max_participants between 2 and 5);

alter table public.guide_group_tours drop constraint if exists group_tours_time_check;
alter table public.guide_group_tours add constraint group_tours_time_check
  check (end_time > start_time);

alter table public.guide_group_tours drop constraint if exists group_tours_status_check;
alter table public.guide_group_tours add constraint group_tours_status_check
  check (status in ('open','full','in_progress','completed','cancelled'));

create table if not exists public.guide_group_tour_members (
  id uuid primary key default gen_random_uuid(),
  group_tour_id uuid not null references public.guide_group_tours(id) on delete cascade,
  visitor_id uuid not null references public.profiles(id) on delete cascade,
  payment_status text not null default 'pending',
  guide_confirmed_payment boolean not null default false,
  visitor_rating integer,
  status text not null default 'confirmed',
  joined_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (group_tour_id, visitor_id)
);

alter table public.guide_group_tour_members
  add column if not exists guide_confirmed_payment boolean not null default false,
  add column if not exists status text not null default 'confirmed',
  add column if not exists updated_at timestamptz not null default now();

alter table public.guide_group_tour_members drop constraint if exists group_member_payment_check;
alter table public.guide_group_tour_members add constraint group_member_payment_check
  check (payment_status in ('pending','paid'));

alter table public.guide_group_tour_members drop constraint if exists group_member_rating_check;
alter table public.guide_group_tour_members add constraint group_member_rating_check
  check (visitor_rating is null or visitor_rating between 1 and 5);

alter table public.guide_group_tour_members drop constraint if exists group_member_status_check;
alter table public.guide_group_tour_members add constraint group_member_status_check
  check (status in ('confirmed','cancelled','completed'));

create index if not exists guide_group_tours_guide_date_idx
  on public.guide_group_tours (guide_id, tour_date, start_time);
create index if not exists guide_group_tour_members_tour_idx
  on public.guide_group_tour_members (group_tour_id);
create index if not exists guide_group_tour_members_visitor_idx
  on public.guide_group_tour_members (visitor_id);

-- Prevent the sixth active participant even if two users click at the same moment.
create or replace function public.enforce_group_tour_capacity()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  capacity integer;
  current_count integer;
begin
  if new.status = 'cancelled' then
    return new;
  end if;

  select max_participants into capacity
  from public.guide_group_tours
  where id = new.group_tour_id
  for update;

  if capacity is null then
    raise exception 'Group tour not found';
  end if;

  select count(*) into current_count
  from public.guide_group_tour_members
  where group_tour_id = new.group_tour_id
    and status <> 'cancelled'
    and (tg_op = 'INSERT' or id <> new.id);

  if current_count >= capacity then
    raise exception 'This group tour is full';
  end if;

  return new;
end;
$$;

drop trigger if exists trg_enforce_group_tour_capacity on public.guide_group_tour_members;
create trigger trg_enforce_group_tour_capacity
before insert or update of status on public.guide_group_tour_members
for each row execute function public.enforce_group_tour_capacity();

-- Keep open/full status synchronized with active participants.
create or replace function public.sync_group_tour_capacity_status()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  target_tour uuid;
  capacity integer;
  current_count integer;
begin
  target_tour := coalesce(new.group_tour_id, old.group_tour_id);

  select max_participants into capacity
  from public.guide_group_tours where id = target_tour;

  select count(*) into current_count
  from public.guide_group_tour_members
  where group_tour_id = target_tour and status <> 'cancelled';

  update public.guide_group_tours
  set status = case
      when status in ('in_progress','completed','cancelled') then status
      when current_count >= capacity then 'full'
      else 'open'
    end,
    updated_at = now()
  where id = target_tour;

  return coalesce(new, old);
end;
$$;

drop trigger if exists trg_sync_group_tour_capacity_status on public.guide_group_tour_members;
create trigger trg_sync_group_tour_capacity_status
after insert or update or delete on public.guide_group_tour_members
for each row execute function public.sync_group_tour_capacity_status();
