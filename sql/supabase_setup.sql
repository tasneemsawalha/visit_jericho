-- Supabase SQL setup for Visit Jericho

-- Enable pgcrypto for gen_random_uuid
create extension if not exists "pgcrypto";

-- Profiles table
create table if not exists profiles (
  id uuid primary key default gen_random_uuid(),
  auth_uid uuid references auth.users(id) on delete cascade unique,
  email text,
  full_name text,
  phone text,
  country text,
  city text,
  date_of_birth date,
  role text default 'visitor',
  avatar_url text,
  created_at timestamptz default now()
);

alter table profiles add column if not exists phone text;
alter table profiles add column if not exists country text;
alter table profiles add column if not exists city text;
alter table profiles add column if not exists date_of_birth date;

alter table profiles drop constraint if exists profiles_role_check;
alter table profiles
  add constraint profiles_role_check
  check (role in ('visitor', 'student', 'family', 'admin'));

-- Landmarks table
create table if not exists landmarks (
  id uuid primary key default gen_random_uuid(),
  slug text unique,
  title_en text not null,
  title_ar text,
  description_en text,
  description_ar text,
  latitude double precision,
  longitude double precision,
  image_url text,
  created_at timestamptz default now()
);

-- Reviews table
create table if not exists reviews (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid references profiles(id) on delete cascade,
  landmark_id uuid references landmarks(id) on delete cascade,
  rating int check (rating >= 1 and rating <= 5),
  comment text,
  created_at timestamptz default now()
);

-- Trip plans
create table if not exists trip_plans (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid references profiles(id) on delete cascade,
  title text,
  notes text,
  created_at timestamptz default now()
);

create table if not exists trip_plan_landmarks (
  id uuid primary key default gen_random_uuid(),
  trip_plan_id uuid references trip_plans(id) on delete cascade,
  landmark_id uuid references landmarks(id) on delete cascade,
  position int,
  notes text
);

-- Enable RLS on all tables
alter table profiles enable row level security;
alter table landmarks enable row level security;
alter table reviews enable row level security;
alter table trip_plans enable row level security;
alter table trip_plan_landmarks enable row level security;

-- Policies
-- profiles: public can insert only via trigger (auth) and users can select their profile
create policy "profiles_select_own" on profiles
  for select using (auth.uid() = auth_uid);

create policy "profiles_insert" on profiles
  for insert with check (true);

-- landmarks: allow public select
create policy "landmarks_select" on landmarks
  for select using (true);

-- reviews: allow select; insert only for authenticated users and profile owner
create policy "reviews_select" on reviews
  for select using (true);

create policy "reviews_insert_auth" on reviews
  for insert with check (profile_id in (select id from profiles where auth_uid = auth.uid()));

-- trip_plans: only owner can select/insert/update/delete
create policy "trip_plans_owner" on trip_plans
  for all using (profile_id in (select id from profiles where auth_uid = auth.uid()));

create policy "trip_plan_landmarks_owner" on trip_plan_landmarks
  for all using (
    exists (
      select 1
      from trip_plans tp
      where tp.id = trip_plan_landmarks.trip_plan_id
        and tp.profile_id in (select id from profiles where auth_uid = auth.uid())
    )
  );

-- Trigger: create profile on auth sign up
create function public.handle_new_user() returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  insert into public.profiles (
    auth_uid,
    email,
    full_name,
    phone,
    country,
    city,
    date_of_birth,
    role,
    created_at
  )
  values (
    new.id,
    new.email,
    new.raw_user_meta_data->>'full_name',
    new.raw_user_meta_data->>'phone',
    new.raw_user_meta_data->>'country',
    new.raw_user_meta_data->>'city',
    nullif(new.raw_user_meta_data->>'date_of_birth', '')::date,
    coalesce(new.raw_user_meta_data->>'role', 'visitor'),
    now()
  )
  on conflict (auth_uid) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- Seed 6 Jericho landmarks (real places)
insert into landmarks (slug, title_en, title_ar, description_en, description_ar, latitude, longitude, image_url)
values
('tell-al-sultan','Tell es-Sultan (Ancient Jericho)','تل السلطان','Archaeological mound with ancient ruins and terraces.','تل آثار بالمواقع القديمة والحدائق.',31.8716,35.4483,null),
('hisham-palace','Hisham Palace','قصر هشام','Early Islamic palace known for its mosaics and ruins.','قصر إسلامي مبكر معروف بالفسيفساء.',31.8711,35.4598,null),
('monastery-st-george','Monastery of St. George','دير مار جورج','Historic monastery near Jericho.','دير تاريخي بالقرب من أريحا.',31.8560,35.4510,null),
('mount-of-temptation','Mount of Temptation','جبل التجربة','Cliff with a monastery overlooking the Jordan Valley.','جبل يضم ديراً ويطل على غور الأردن.',31.8733,35.4400,null),
('old-city-jericho','Old City of Jericho','المدينة القديمة أريحا','The historic old city area with traditional markets.','المدينة القديمة ذات الأسواق التقليدية.',31.8710,35.4470,null),
('hisham-bathhouse','Hisham Bathhouse','حمامات هشام','Remains of bathhouse near Hisham Palace.','بقايا الحمامات بالقرب من قصر هشام.',31.8712,35.4595,null)
on conflict (slug) do nothing;
