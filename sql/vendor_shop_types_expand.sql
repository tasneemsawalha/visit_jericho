-- Expand vendor shop types (juice shop, cafe, etc.)
-- Run on Supabase after vendor_shops_setup.sql

alter table vendor_shops drop constraint if exists vendor_shops_shop_type_check;
alter table vendor_shops
  add constraint vendor_shops_shop_type_check
  check (shop_type in (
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
  ));
