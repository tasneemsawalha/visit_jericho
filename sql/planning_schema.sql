-- Visit Plan Engine — dynamic planning schema
-- Run after supabase_setup.sql and dynamic_routes_setup.sql

-- ---------------------------------------------------------------------------
-- Destinations (city / country anchors for map center & filtering)
-- ---------------------------------------------------------------------------
create table if not exists destinations (
  id uuid primary key default gen_random_uuid(),
  slug text unique not null,
  city text not null,
  country text not null,
  title_en text not null,
  title_ar text,
  center_latitude double precision not null,
  center_longitude double precision not null,
  default_zoom int default 14,
  is_active boolean default true,
  created_at timestamptz default now()
);

-- ---------------------------------------------------------------------------
-- Interest catalog
-- ---------------------------------------------------------------------------
create table if not exists interests (
  id uuid primary key default gen_random_uuid(),
  slug text unique not null,
  title_en text not null,
  title_ar text,
  category text, -- heritage, nature, culture, food, family, education, adventure
  created_at timestamptz default now()
);

-- ---------------------------------------------------------------------------
-- Extend landmarks for dynamic selection
-- ---------------------------------------------------------------------------
alter table landmarks add column if not exists destination_slug text references destinations(slug);
alter table landmarks add column if not exists city text;
alter table landmarks add column if not exists country text;
alter table landmarks add column if not exists category text; -- archaeological, religious, cultural, natural, market
alter table landmarks add column if not exists trip_types text[] default '{}'; -- heritage, scenic, cultural, family, educational, adventure, quick
alter table landmarks add column if not exists budget_tier text default 'medium'
  check (budget_tier in ('free', 'low', 'medium', 'high'));
alter table landmarks add column if not exists entry_cost_min numeric(10,2) default 0;
alter table landmarks add column if not exists entry_cost_max numeric(10,2) default 0;
alter table landmarks add column if not exists visit_effort text default 'easy'
  check (visit_effort in ('low', 'easy', 'medium', 'hard'));
alter table landmarks add column if not exists typical_duration_minutes int default 30;
alter table landmarks add column if not exists priority_score int default 50 check (priority_score between 0 and 100);
alter table landmarks add column if not exists audio_en_url text;
alter table landmarks add column if not exists audio_ar_url text;
alter table landmarks add column if not exists label_en text;
alter table landmarks add column if not exists label_ar text;
alter table landmarks add column if not exists is_active boolean default true;

-- ---------------------------------------------------------------------------
-- Landmark ↔ interest tags
-- ---------------------------------------------------------------------------
create table if not exists landmark_interests (
  id uuid primary key default gen_random_uuid(),
  landmark_id uuid references landmarks(id) on delete cascade,
  interest_slug text references interests(slug) on delete cascade,
  weight int default 1 check (weight between 1 and 10),
  unique(landmark_id, interest_slug)
);

-- ---------------------------------------------------------------------------
-- Activities (experiences linked to landmarks)
-- ---------------------------------------------------------------------------
create table if not exists activities (
  id uuid primary key default gen_random_uuid(),
  slug text unique not null,
  landmark_id uuid references landmarks(id) on delete set null,
  title_en text not null,
  title_ar text,
  description_en text,
  description_ar text,
  activity_type text not null, -- visit, workshop, tour, meal, rest, talk
  trip_types text[] default '{}',
  budget_tier text default 'medium'
    check (budget_tier in ('free', 'low', 'medium', 'high')),
  cost_min numeric(10,2) default 0,
  cost_max numeric(10,2) default 0,
  duration_minutes int default 30,
  effort text default 'easy' check (effort in ('low', 'easy', 'medium', 'hard')),
  icon text,
  target_roles text[] default '{visitor,student,family}',
  interest_slugs text[] default '{}',
  is_active boolean default true,
  priority_score int default 50,
  created_at timestamptz default now()
);

-- ---------------------------------------------------------------------------
-- User planning preferences (persisted per profile)
-- ---------------------------------------------------------------------------
create table if not exists user_plan_preferences (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid references profiles(id) on delete cascade unique,
  preferred_duration text default 'half_day'
    check (preferred_duration in ('short', 'half_day', 'full_day')),
  preferred_budget text default 'medium'
    check (preferred_budget in ('low', 'medium', 'high', 'flexible')),
  preferred_trip_type text default 'balanced'
    check (preferred_trip_type in ('balanced', 'heritage', 'scenic', 'cultural', 'family', 'educational', 'adventure', 'quick')),
  interest_slugs text[] default '{}',
  preferred_pace text default 'easy'
    check (preferred_pace in ('relaxed', 'easy', 'moderate', 'intensive')),
  updated_at timestamptz default now()
);

-- ---------------------------------------------------------------------------
-- Extend app_routes for trip-type metadata
-- ---------------------------------------------------------------------------
alter table app_routes add column if not exists trip_type text;
alter table app_routes add column if not exists max_stops int;
alter table app_routes add column if not exists min_stops int;
alter table app_routes add column if not exists preferred_duration text;
alter table app_routes add column if not exists preferred_budget text;
alter table app_routes add column if not exists is_active boolean default true;

-- ---------------------------------------------------------------------------
-- Plan generation log (variety tracking — avoids repeating same plan)
-- ---------------------------------------------------------------------------
create table if not exists plan_generation_log (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid references profiles(id) on delete cascade,
  generated_at timestamptz default now(),
  variety_seed text,
  selected_landmark_slugs text[],
  selected_route_id text,
  preferences jsonb
);

-- ---------------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------------
alter table destinations enable row level security;
alter table interests enable row level security;
alter table landmark_interests enable row level security;
alter table activities enable row level security;
alter table user_plan_preferences enable row level security;
alter table plan_generation_log enable row level security;

create policy "destinations_select" on destinations for select using (is_active = true);
create policy "interests_select" on interests for select using (true);
create policy "landmark_interests_select" on landmark_interests for select using (true);
create policy "activities_select" on activities for select using (is_active = true);

create policy "user_plan_preferences_owner" on user_plan_preferences
  for all using (profile_id in (select id from profiles where auth_uid = auth.uid()));

create policy "plan_generation_log_owner" on plan_generation_log
  for all using (profile_id in (select id from profiles where auth_uid = auth.uid()));

-- ---------------------------------------------------------------------------
-- Backfill existing Jericho landmarks (coordinates from supabase_setup.sql)
-- ---------------------------------------------------------------------------
insert into destinations (slug, city, country, title_en, title_ar, center_latitude, center_longitude, default_zoom)
values ('jericho-palestine', 'Jericho', 'Palestine', 'Jericho', 'أريحا', 31.8680, 35.4500, 14)
on conflict (slug) do nothing;

update landmarks set
  destination_slug = 'jericho-palestine',
  city = 'Jericho',
  country = 'Palestine',
  category = case slug
    when 'tell-al-sultan' then 'archaeological'
    when 'hisham-palace' then 'archaeological'
    when 'hisham-bathhouse' then 'archaeological'
    when 'monastery-st-george' then 'religious'
    when 'mount-of-temptation' then 'natural'
    when 'old-city-jericho' then 'cultural'
    else category
  end,
  trip_types = case slug
    when 'tell-al-sultan' then array['heritage','educational','cultural']
    when 'hisham-palace' then array['heritage','educational','scenic']
    when 'hisham-bathhouse' then array['heritage','educational']
    when 'monastery-st-george' then array['heritage','religious','scenic']
    when 'mount-of-temptation' then array['scenic','adventure','heritage']
    when 'old-city-jericho' then array['cultural','family','quick']
    else trip_types
  end,
  budget_tier = case slug
    when 'tell-al-sultan' then 'low'
    when 'old-city-jericho' then 'low'
    when 'monastery-st-george' then 'free'
    when 'mount-of-temptation' then 'medium'
    else 'medium'
  end,
  entry_cost_min = case slug
    when 'tell-al-sultan' then 2
    when 'hisham-palace' then 5
    when 'hisham-bathhouse' then 3
    when 'mount-of-temptation' then 8
    else 0
  end,
  entry_cost_max = case slug
    when 'tell-al-sultan' then 5
    when 'hisham-palace' then 10
    when 'hisham-bathhouse' then 7
    when 'mount-of-temptation' then 15
    else 0
  end,
  typical_duration_minutes = case slug
    when 'tell-al-sultan' then 60
    when 'hisham-palace' then 90
    when 'hisham-bathhouse' then 30
    when 'monastery-st-george' then 45
    when 'mount-of-temptation' then 75
    when 'old-city-jericho' then 40
    else 30
  end,
  priority_score = case slug
    when 'tell-al-sultan' then 95
    when 'old-city-jericho' then 90
    when 'hisham-palace' then 88
    when 'mount-of-temptation' then 85
    when 'monastery-st-george' then 80
    when 'hisham-bathhouse' then 70
    else 50
  end,
  label_en = case slug
    when 'tell-al-sultan' then 'Ancient site'
    when 'hisham-palace' then 'Palace ruins'
    when 'hisham-bathhouse' then 'Historic baths'
    when 'monastery-st-george' then 'Monastery'
    when 'mount-of-temptation' then 'Panorama'
    when 'old-city-jericho' then 'Local life'
    else label_en
  end,
  label_ar = case slug
    when 'tell-al-sultan' then 'موقع أثري'
    when 'hisham-palace' then 'قصور أموية'
    when 'hisham-bathhouse' then 'حمامات تاريخية'
    when 'monastery-st-george' then 'دير'
    when 'mount-of-temptation' then 'إطلالة'
    when 'old-city-jericho' then 'حياة محلية'
    else label_ar
  end,
  is_active = true
where slug in (
  'tell-al-sultan','hisham-palace','monastery-st-george',
  'mount-of-temptation','old-city-jericho','hisham-bathhouse'
);

-- Remove placeholder image URLs
update landmarks set image_url = null where image_url like 'https://example.com/%';

-- Interest catalog
insert into interests (slug, title_en, title_ar, category) values
  ('archaeology', 'Archaeology', 'آثار', 'heritage'),
  ('history', 'History', 'تاريخ', 'heritage'),
  ('religion', 'Religion & Spirituality', 'دين وروحانية', 'heritage'),
  ('nature', 'Nature & Views', 'طبيعة وإطلالات', 'nature'),
  ('photography', 'Photography', 'تصوير', 'nature'),
  ('local-culture', 'Local Culture', 'ثقافة محلية', 'culture'),
  ('markets', 'Markets & Shopping', 'أسواق وتسوق', 'culture'),
  ('food', 'Food & Dining', 'طعام ومأكولات', 'food'),
  ('family', 'Family Friendly', 'مناسب للعائلة', 'family'),
  ('education', 'Educational', 'تعليمي', 'education'),
  ('adventure', 'Adventure', 'مغامرة', 'adventure')
on conflict (slug) do nothing;

-- Link landmarks to interests
insert into landmark_interests (landmark_id, interest_slug, weight)
select l.id, i.slug, w.weight
from landmarks l
cross join lateral (values
  ('tell-al-sultan', 'archaeology', 10),
  ('tell-al-sultan', 'history', 10),
  ('tell-al-sultan', 'education', 8),
  ('hisham-palace', 'archaeology', 9),
  ('hisham-palace', 'history', 9),
  ('hisham-palace', 'photography', 7),
  ('hisham-bathhouse', 'archaeology', 8),
  ('hisham-bathhouse', 'history', 7),
  ('monastery-st-george', 'religion', 10),
  ('monastery-st-george', 'history', 7),
  ('mount-of-temptation', 'nature', 10),
  ('mount-of-temptation', 'photography', 9),
  ('mount-of-temptation', 'adventure', 7),
  ('mount-of-temptation', 'religion', 6),
  ('old-city-jericho', 'local-culture', 10),
  ('old-city-jericho', 'markets', 9),
  ('old-city-jericho', 'food', 7),
  ('old-city-jericho', 'family', 8)
) as w(landmark_slug, interest_slug, weight)
join interests i on i.slug = w.interest_slug
where l.slug = w.landmark_slug
on conflict (landmark_id, interest_slug) do nothing;

-- Activities linked to real landmarks
insert into activities (slug, landmark_id, title_en, title_ar, description_en, description_ar,
  activity_type, trip_types, budget_tier, cost_min, cost_max, duration_minutes, effort, icon, target_roles, interest_slugs, priority_score)
select
  a.slug,
  l.id,
  a.title_en, a.title_ar, a.description_en, a.description_ar,
  a.activity_type, a.trip_types, a.budget_tier, a.cost_min, a.cost_max,
  a.duration_minutes, a.effort, a.icon, a.target_roles, a.interest_slugs, a.priority_score
from landmarks l
join lateral (values
  ('tell-al-sultan', 'explore-tell-es-sultan', 'Explore Tell es-Sultan', 'استكشاف تل السلطان',
   'Guided walk through the archaeological mound with historical context.',
   'جولة في التل الأثري مع سياق تاريخي.',
   'visit', array['heritage','educational'], 'low', 2, 5, 60, 'easy', 'account_balance', array['visitor','student','family'], array['archaeology','history'], 95),
  ('hisham-palace', 'tour-hisham-palace', 'Hisham Palace Tour', 'جولة في قصر هشام',
   'Walk the Umayyad palace ruins and mosaic floors.',
   'جولة في أنقاض القصر الأموي والفسيفساء.',
   'tour', array['heritage','educational','scenic'], 'medium', 5, 10, 90, 'medium', 'account_balance', array['visitor','student'], array['archaeology','history'], 90),
  ('old-city-jericho', 'old-city-walk', 'Old City Walking Tour', 'جولة في المدينة القديمة',
   'Stroll through traditional markets and local streets.',
   'تجول في الأسواق التقليدية والشوارع المحلية.',
   'tour', array['cultural','family','quick'], 'low', 0, 8, 45, 'easy', 'explore', array['visitor','student','family'], array['local-culture','markets'], 88),
  ('mount-of-temptation', 'cable-car-viewpoint', 'Mount of Temptation Viewpoint', 'إطلالة جبل التجربة',
   'Cable car ascent and panoramic Jordan Valley views.',
   'صعود التلفريك وإطلالة على غور الأردن.',
   'visit', array['scenic','adventure'], 'medium', 8, 15, 75, 'medium', 'landscape', array['visitor','family'], array['nature','photography'], 85),
  ('monastery-st-george', 'monastery-visit', 'Monastery of St. George', 'زيارة دير مار جورج',
   'Visit the historic cliff-side monastery.',
   'زيارة الدير التاريخي على الجرف.',
   'visit', array['heritage','scenic'], 'free', 0, 0, 45, 'easy', 'menu_book', array['visitor','student'], array['religion','history'], 80),
  ('hisham-bathhouse', 'bathhouse-visit', 'Hisham Bathhouse Visit', 'زيارة حمامات هشام',
   'Explore the bathhouse remains near the palace complex.',
   'استكشاف بقايا الحمامات قرب مجمع القصر.',
   'visit', array['heritage','educational'], 'low', 3, 7, 30, 'easy', 'account_balance', array['student','visitor'], array['archaeology'], 70)
) as a(landmark_slug, slug, title_en, title_ar, description_en, description_ar,
       activity_type, trip_types, budget_tier, cost_min, cost_max, duration_minutes, effort, icon, target_roles, interest_slugs, priority_score)
on l.slug = a.landmark_slug
on conflict (slug) do nothing;

-- Complete route metadata
update app_routes set
  trip_type = case id
    when 'visitor_auto' then 'balanced'
    when 'visitor_scenic' then 'scenic'
    when 'visitor_short' then 'quick'
    when 'student_auto' then 'educational'
    when 'student_heritage' then 'heritage'
    else trip_type
  end,
  min_stops = case id
    when 'visitor_short' then 2
    when 'student_heritage' then 3
    else 3
  end,
  max_stops = case id
    when 'visitor_short' then 3
    when 'visitor_scenic' then 4
    when 'student_heritage' then 4
    else 5
  end,
  preferred_duration = case id
    when 'visitor_short' then 'short'
    when 'visitor_scenic' then 'half_day'
    when 'student_heritage' then 'half_day'
    else 'half_day'
  end,
  preferred_budget = 'medium',
  is_active = true
where id in ('visitor_auto','visitor_scenic','visitor_short','student_auto','student_heritage');

-- Complete route ↔ landmark linkages for all routes
insert into app_route_landmarks (route_id, landmark_slug, position, expected_duration_minutes, expected_crowd, best_visit_time) values
  ('visitor_scenic', 'mount-of-temptation', 1, 75, 'medium', '08:00-11:00'),
  ('visitor_scenic', 'monastery-st-george', 2, 45, 'low', '09:00-12:00'),
  ('visitor_scenic', 'hisham-palace', 3, 60, 'medium', '10:00-14:00'),
  ('visitor_short', 'old-city-jericho', 1, 30, 'high', '09:00-12:00'),
  ('visitor_short', 'tell-al-sultan', 2, 45, 'medium', '09:00-12:00'),
  ('student_heritage', 'tell-al-sultan', 1, 60, 'medium', '08:00-10:00'),
  ('student_heritage', 'hisham-palace', 2, 90, 'low', '10:00-13:00'),
  ('student_heritage', 'hisham-bathhouse', 3, 30, 'low', '13:00-15:00'),
  ('student_heritage', 'monastery-st-george', 4, 45, 'low', '14:00-16:00')
on conflict (route_id, landmark_slug) do nothing;

insert into app_routes (id, title_en, title_ar, summary_en, summary_ar, route_kind, accent_color, target_role, trip_type, min_stops, max_stops, preferred_duration, preferred_budget, is_active) values
  ('student_scenic', 'Scenic Route', 'المسار السياحي', 'A visually rich route for relaxed sightseeing and photos.', 'مسار بصري غني للتنزه الهادئ والتصوير.', 'scenic-route', '#F59E0B', 'student', 'scenic', 3, 4, 'half_day', 'medium', true),
  ('student_short', 'Short Route', 'المسار المختصر', 'Fast, compact route for limited time and quick visits.', 'مسار سريع ومختصر لوقت محدود وزيارة قصيرة.', 'quick-route', '#34D399', 'student', 'quick', 2, 3, 'short', 'low', true)
on conflict (id) do nothing;

insert into app_route_landmarks (route_id, landmark_slug, position, expected_duration_minutes, expected_crowd, best_visit_time) values
  ('student_scenic', 'mount-of-temptation', 1, 75, 'medium', '08:00-11:00'),
  ('student_scenic', 'tell-al-sultan', 2, 45, 'medium', '09:00-12:00'),
  ('student_scenic', 'old-city-jericho', 3, 35, 'high', '11:00-14:00'),
  ('student_short', 'old-city-jericho', 1, 30, 'high', '09:00-12:00'),
  ('student_short', 'tell-al-sultan', 2, 45, 'medium', '10:00-13:00')
on conflict (route_id, landmark_slug) do nothing;
