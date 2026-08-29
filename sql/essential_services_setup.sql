-- Essential services map layer (hospitals, pharmacies, supermarkets, etc.)
-- Run after planning_schema.sql

create table if not exists essential_services (
  id uuid primary key default gen_random_uuid(),
  slug text unique not null,
  title_en text not null,
  title_ar text,
  service_type text not null
    check (service_type in ('hospital', 'pharmacy', 'supermarket', 'mall', 'atm', 'restaurant', 'police', 'mosque')),
  latitude double precision not null,
  longitude double precision not null,
  city text default 'Jericho',
  country text default 'Palestine',
  address_hint text,
  is_active boolean default true,
  priority int default 50,
  created_at timestamptz default now()
);

alter table essential_services enable row level security;
create policy "essential_services_select" on essential_services for select using (is_active = true);

insert into essential_services (slug, title_en, title_ar, service_type, latitude, longitude, address_hint, priority) values
  ('jericho-gov-hospital', 'Jericho Government Hospital', 'مستشفى أريحا الحكومي', 'hospital', 31.8692, 35.4594, 'Near city center', 95),
  ('red-crescent-jericho', 'Palestinian Red Crescent', 'الهلال الأحمر الفلسطيني', 'hospital', 31.8678, 35.4568, 'Main street', 90),
  ('st-louis-hospital', 'St. Louis Hospital', 'مستشفى القديس لويس', 'hospital', 31.8645, 35.4612, 'South Jericho', 85),
  ('city-pharmacy-jericho', 'City Pharmacy', 'صيدلية المدينة', 'pharmacy', 31.8708, 35.4468, 'Old City', 88),
  ('main-pharmacy-jericho', 'Main Street Pharmacy', 'صيدلية الشارع الرئيسي', 'pharmacy', 31.8689, 35.4515, 'Downtown', 86),
  ('sultan-center-jericho', 'Sultan Center Supermarket', 'سوبرماركت سلطان', 'supermarket', 31.8712, 35.4480, 'Old City area', 92),
  ('jericho-market', 'Jericho Central Market', 'سوق أريحا المركزي', 'supermarket', 31.8705, 35.4465, 'Old City', 90),
  ('jericho-plaza', 'Jericho Plaza Mall', 'بلازا أريحا', 'mall', 31.8720, 35.4520, 'Commercial district', 80),
  ('palestine-bank-atm', 'Bank of Palestine ATM', 'صراف بنك فلسطين', 'atm', 31.8695, 35.4502, 'City center', 75),
  ('arab-bank-atm', 'Arab Bank ATM', 'صراف البنك العربي', 'atm', 31.8682, 35.4490, 'Main road', 74),
  ('huda-restaurant', 'Huda Restaurant', 'مطعم هدى', 'restaurant', 31.8710, 35.4475, 'Old City', 82),
  ('jericho-garden-restaurant', 'Jericho Garden Restaurant', 'مطعم حدائق أريحا', 'restaurant', 31.8675, 35.4540, 'Near hotels', 80),
  ('jericho-police', 'Jericho Police Station', 'مركز شرطة أريحا', 'police', 31.8688, 35.4538, 'Municipality area', 88),
  ('omar-mosque-jericho', 'Omar Mosque', 'مسجد عمر', 'mosque', 31.8700, 35.4470, 'Old City', 70)
on conflict (slug) do update set
  title_en = excluded.title_en,
  title_ar = excluded.title_ar,
  service_type = excluded.service_type,
  latitude = excluded.latitude,
  longitude = excluded.longitude,
  is_active = true;
