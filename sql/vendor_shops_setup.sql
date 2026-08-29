-- Vendor shops & products (Visit Jericho MVP)
-- Run after supabase_setup.sql

alter table profiles
  drop constraint if exists profiles_role_check;

alter table profiles
  add constraint profiles_role_check
  check (
    role in (
      'visitor',
      'student',
      'family',
      'admin',
      'vendor'
    )
  );

create table if not exists vendor_shops (
  id uuid primary key default gen_random_uuid(),

  owner_profile_id uuid not null
    references profiles(id)
    on delete cascade
    unique,

  name_en text not null,
  name_ar text,

  shop_type text not null default 'other'
    check (
      shop_type in (
        'kiosk',
        'souvenirs',
        'juice_shop',
        'cafe',
        'food_drinks',
        'handicrafts',
        'local_products',
        'pharmacy',
        'mini_market',
        'other'
      )
    ),

  description_en text,
  description_ar text,

  latitude double precision,
  longitude double precision,

  city text not null default 'Jericho',
  country text not null default 'Palestine',

  cover_image_url text,
  opening_hours text,

  -- Shop contact information
  phone text,
  website_url text,

  status text not null default 'pending'
    check (
      status in (
        'pending',
        'approved',
        'rejected',
        'suspended'
      )
    ),

  rejection_reason text,

  has_pending_review boolean not null default false,
  pending_changes jsonb,

  is_active boolean not null default true,

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Add the new columns when the table already exists.
alter table vendor_shops
  add column if not exists phone text;

alter table vendor_shops
  add column if not exists website_url text;

create table if not exists vendor_products (
  id uuid primary key default gen_random_uuid(),

  shop_id uuid not null
    references vendor_shops(id)
    on delete cascade,

  name_en text not null,
  name_ar text,

  description_en text,
  description_ar text,

  price numeric(10, 2) not null
    check (price >= 0),

  currency text not null default 'ILS',

  image_url text,

  is_available boolean not null default true,
  sort_order int not null default 0,

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists vendor_shops_status_idx
  on vendor_shops(status);

create index if not exists vendor_shops_city_idx
  on vendor_shops(city);

create index if not exists vendor_products_shop_idx
  on vendor_products(shop_id);

alter table vendor_shops enable row level security;
alter table vendor_products enable row level security;

-- Make the file safe to run more than once.
drop policy if exists "vendor_shops_public_select"
  on vendor_shops;

drop policy if exists "vendor_products_public_select"
  on vendor_products;

-- Public users can see approved and active shops
-- only when the shop has a map location.
create policy "vendor_shops_public_select"
  on vendor_shops
  for select
  using (
    status = 'approved'
    and is_active = true
    and latitude is not null
    and longitude is not null
  );

-- Products are visible only when their shop is
-- approved and active.
create policy "vendor_products_public_select"
  on vendor_products
  for select
  using (
    exists (
      select 1
      from vendor_shops vs
      where vs.id = vendor_products.shop_id
        and vs.status = 'approved'
        and vs.is_active = true
    )
  );