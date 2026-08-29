-- =========================================================
-- Vendor verification system
-- Run after vendor_shops_setup.sql
-- =========================================================

create extension if not exists "pgcrypto";

-- ---------------------------------------------------------
-- 1. Require verification only for NEW shops.
-- Existing shops remain unaffected.
-- ---------------------------------------------------------

do $$
begin
  if not exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'vendor_shops'
      and column_name = 'verification_required'
  ) then

    -- Existing shops receive false when the column is created.
    alter table public.vendor_shops
      add column verification_required boolean
      not null
      default false;

    -- Shops created after this migration receive true.
    alter table public.vendor_shops
      alter column verification_required
      set default true;

  else
    -- Safe when the migration is run again.
    alter table public.vendor_shops
      alter column verification_required
      set default true;
  end if;
end
$$;

-- ---------------------------------------------------------
-- 2. Vendor verification applications
-- ---------------------------------------------------------

create table if not exists public.vendor_verifications (
  id uuid primary key default gen_random_uuid(),

  shop_id uuid not null unique
    references public.vendor_shops(id)
    on delete cascade,

  owner_profile_id uuid not null
    references public.profiles(id)
    on delete cascade,

  -- Do not store the full national ID as plain text.
  national_id_last4 text,
  national_id_hash text,

  -- Paths inside a private Supabase Storage bucket.
  id_document_path text,

  business_license_number text,
  business_license_path text,

  verified_phone text,
  phone_verified_at timestamptz,

  status text not null default 'draft'
    check (
      status in (
        'draft',
        'submitted',
        'needs_changes',
        'approved',
        'rejected'
      )
    ),

  admin_notes text,

  submitted_at timestamptz,
  reviewed_at timestamptz,

  reviewed_by uuid
    references public.profiles(id)
    on delete set null,

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------
-- 3. Helpful indexes
-- ---------------------------------------------------------

create index if not exists vendor_verifications_status_idx
  on public.vendor_verifications(status);

create index if not exists vendor_verifications_owner_idx
  on public.vendor_verifications(owner_profile_id);

create index if not exists vendor_verifications_submitted_idx
  on public.vendor_verifications(submitted_at desc);

-- ---------------------------------------------------------
-- 4. Automatically update updated_at
-- ---------------------------------------------------------

create or replace function
  public.set_vendor_verifications_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists
  vendor_verifications_updated_at_trigger
on public.vendor_verifications;

create trigger vendor_verifications_updated_at_trigger
before update on public.vendor_verifications
for each row
execute function
  public.set_vendor_verifications_updated_at();

-- ---------------------------------------------------------
-- 5. Security
-- ---------------------------------------------------------

alter table public.vendor_verifications
  enable row level security;

-- No public policies are added intentionally.
-- The table will be accessed through the protected Node.js API
-- using the Supabase service role.