-- Online ordering system for Visit Jericho
-- Run after vendor_shops_setup.sql

create extension if not exists "pgcrypto";

-- =====================================================
-- 1. Shop online-order settings
-- =====================================================

alter table vendor_shops
  add column if not exists accepts_online_orders
  boolean not null default false;

alter table vendor_shops
  add column if not exists supports_pickup
  boolean not null default true;

alter table vendor_shops
  add column if not exists supports_delivery
  boolean not null default false;

alter table vendor_shops
  add column if not exists delivery_fee
  numeric(10, 2) not null default 0;

alter table vendor_shops
  add column if not exists minimum_order
  numeric(10, 2) not null default 0;

-- =====================================================
-- 2. Product stock settings
-- =====================================================

alter table vendor_products
  add column if not exists stock_quantity
  integer not null default 0;

alter table vendor_products
  add column if not exists max_per_order
  integer not null default 10;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'vendor_products_stock_quantity_check'
  ) then
    alter table vendor_products
      add constraint vendor_products_stock_quantity_check
      check (stock_quantity >= 0);
  end if;
end
$$;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'vendor_products_max_per_order_check'
  ) then
    alter table vendor_products
      add constraint vendor_products_max_per_order_check
      check (max_per_order > 0);
  end if;
end
$$;

-- =====================================================
-- 3. Orders table
-- =====================================================

create table if not exists vendor_orders (
  id uuid primary key default gen_random_uuid(),

  order_number bigint
    generated always as identity unique,

  customer_profile_id uuid not null
    references profiles(id)
    on delete restrict,

  shop_id uuid not null
    references vendor_shops(id)
    on delete restrict,

  status text not null default 'pending'
    check (
      status in (
        'pending',
        'accepted',
        'preparing',
        'ready',
        'out_for_delivery',
        'completed',
        'rejected',
        'cancelled'
      )
    ),

  fulfillment_type text not null
    check (
      fulfillment_type in (
        'pickup',
        'delivery'
      )
    ),

  payment_method text not null
    check (
      payment_method in (
        'cash_on_pickup',
        'cash_on_delivery',
        'online'
      )
    ),

  payment_status text not null default 'pending'
    check (
      payment_status in (
        'pending',
        'paid',
        'failed',
        'refunded'
      )
    ),

  currency text not null default 'ILS',

  customer_name text not null,
  customer_phone text not null,

  delivery_address text,
  customer_notes text,

  rejection_reason text,
  cancellation_reason text,

  subtotal numeric(10, 2) not null
    check (subtotal >= 0),

  delivery_fee numeric(10, 2) not null default 0
    check (delivery_fee >= 0),

  total numeric(10, 2) not null
    check (total >= 0),

  accepted_at timestamptz,
  completed_at timestamptz,

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint vendor_orders_delivery_address_check
  check (
    fulfillment_type <> 'delivery'
    or nullif(trim(delivery_address), '') is not null
  )
);

-- =====================================================
-- 4. Order items table
-- =====================================================

create table if not exists vendor_order_items (
  id uuid primary key default gen_random_uuid(),

  order_id uuid not null
    references vendor_orders(id)
    on delete cascade,

  product_id uuid
    references vendor_products(id)
    on delete set null,

  -- Product information is copied at order time.
  -- Old orders remain correct if the product changes.
  product_name_en text not null,
  product_name_ar text,
  product_image_url text,

  unit_price numeric(10, 2) not null
    check (unit_price >= 0),

  quantity integer not null
    check (quantity > 0),

  line_total numeric(10, 2) not null
    check (line_total >= 0),

  created_at timestamptz not null default now()
);

-- =====================================================
-- 5. Indexes
-- =====================================================

create index if not exists vendor_orders_customer_idx
  on vendor_orders(customer_profile_id);

create index if not exists vendor_orders_shop_idx
  on vendor_orders(shop_id);

create index if not exists vendor_orders_status_idx
  on vendor_orders(status);

create index if not exists vendor_orders_created_at_idx
  on vendor_orders(created_at desc);

create index if not exists vendor_order_items_order_idx
  on vendor_order_items(order_id);

-- =====================================================
-- 6. Automatically update updated_at
-- =====================================================

create or replace function update_vendor_order_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists vendor_orders_updated_at_trigger
  on vendor_orders;

create trigger vendor_orders_updated_at_trigger
before update on vendor_orders
for each row
execute function update_vendor_order_updated_at();

-- =====================================================
-- 7. Row Level Security
-- Writes will be handled securely by the Node.js API.
-- =====================================================

alter table vendor_orders enable row level security;
alter table vendor_order_items enable row level security;

drop policy if exists "vendor_orders_customer_select"
  on vendor_orders;

drop policy if exists "vendor_orders_owner_select"
  on vendor_orders;

drop policy if exists "vendor_order_items_customer_select"
  on vendor_order_items;

drop policy if exists "vendor_order_items_owner_select"
  on vendor_order_items;

-- Customer can read their own orders.
create policy "vendor_orders_customer_select"
  on vendor_orders
  for select
  using (
    customer_profile_id in (
      select id
      from profiles
      where auth_uid = auth.uid()
    )
  );

-- Vendor can read orders belonging to their shop.
create policy "vendor_orders_owner_select"
  on vendor_orders
  for select
  using (
    exists (
      select 1
      from vendor_shops
      join profiles
        on profiles.id = vendor_shops.owner_profile_id
      where vendor_shops.id = vendor_orders.shop_id
        and profiles.auth_uid = auth.uid()
    )
  );

-- Customer can read items from their own orders.
create policy "vendor_order_items_customer_select"
  on vendor_order_items
  for select
  using (
    exists (
      select 1
      from vendor_orders
      join profiles
        on profiles.id = vendor_orders.customer_profile_id
      where vendor_orders.id = vendor_order_items.order_id
        and profiles.auth_uid = auth.uid()
    )
  );

-- Vendor can read items from orders for their shop.
create policy "vendor_order_items_owner_select"
  on vendor_order_items
  for select
  using (
    exists (
      select 1
      from vendor_orders
      join vendor_shops
        on vendor_shops.id = vendor_orders.shop_id
      join profiles
        on profiles.id = vendor_shops.owner_profile_id
      where vendor_orders.id = vendor_order_items.order_id
        and profiles.auth_uid = auth.uid()
    )
  );