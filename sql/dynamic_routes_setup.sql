-- Dynamic Routes Setup for Visit Jericho

-- Table for routes (e.g., Auto Route, Heritage Route, Short Route)
create table if not exists app_routes (
  id text primary key,
  title_en text not null,
  title_ar text not null,
  summary_en text,
  summary_ar text,
  route_kind text,
  accent_color text,
  target_role text -- e.g., 'student', 'visitor', or 'all'
);

-- Table to link routes with landmarks and determine their order
create table if not exists app_route_landmarks (
  id uuid primary key default gen_random_uuid(),
  route_id text references app_routes(id) on delete cascade,
  landmark_slug text references landmarks(slug) on delete cascade,
  position int not null,
  best_visit_time text,
  expected_duration_minutes int default 20,
  expected_crowd text default 'low',
  unique(route_id, landmark_slug)
);

-- Enable RLS
alter table app_routes enable row level security;
alter table app_route_landmarks enable row level security;

create policy "app_routes_select" on app_routes for select using (true);
create policy "app_route_landmarks_select" on app_route_landmarks for select using (true);

-- Insert Data for Visitor Routes
insert into app_routes (id, title_en, title_ar, summary_en, summary_ar, route_kind, accent_color, target_role) values
('visitor_auto', 'Auto Route', 'المسار التلقائي', 'A comfortable visitor loop with Jericho’s top landmarks.', 'مسار زائر مريح يمر بأهم معالم أريحا.', 'visitor-route', '#4FD1C5', 'visitor'),
('visitor_scenic', 'Scenic Route', 'المسار السياحي', 'A photo-friendly route through relaxed viewpoint stops.', 'مسار مناسب للتصوير مع محطات إطلالة مريحة.', 'scenic-route', '#F59E0B', 'visitor'),
('visitor_short', 'Short Route', 'المسار المختصر', 'A shorter route for visitors with limited time.', 'مسار أقصر للزوار أصحاب الوقت المحدود.', 'quick-route', '#34D399', 'visitor'),
-- Insert Data for Student Routes
('student_auto', 'Auto Route', 'المسار التلقائي', 'Curated learning loop through Jericho’s key heritage stops.', 'مسار تعليمي منسق يمر بأهم المحطات التراثية في أريحا.', 'student-route', '#7DD3FC', 'student'),
('student_heritage', 'Heritage Route', 'مسار التراث', 'Best for students who want archaeology, history, and context.', 'الأفضل للطلاب الذين يريدون الآثار والتاريخ والسياق.', 'heritage-route', '#38BDF8', 'student');

-- Insert Linkages for visitor_auto (Using the slugs from supabase_setup.sql)
insert into app_route_landmarks (route_id, landmark_slug, position, expected_duration_minutes, expected_crowd) values
('visitor_auto', 'tell-al-sultan', 1, 45, 'medium'),
('visitor_auto', 'old-city-jericho', 2, 30, 'high'),
('visitor_auto', 'hisham-palace', 3, 60, 'medium');

-- Insert Linkages for student_auto
insert into app_route_landmarks (route_id, landmark_slug, position, expected_duration_minutes, expected_crowd) values
('student_auto', 'tell-al-sultan', 1, 60, 'medium'),
('student_auto', 'hisham-palace', 2, 90, 'low'),
('student_auto', 'monastery-st-george', 3, 45, 'low');
