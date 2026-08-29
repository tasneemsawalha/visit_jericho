-- Core roles for Visit Jericho graduation project: visitor, student, family
-- Admin is assigned manually in profiles (not available at public signup).
-- Run after planning_schema.sql and role_routes_setup.sql.

-- Ensure profiles role constraint includes the three public roles + admin
alter table profiles drop constraint if exists profiles_role_check;
alter table profiles
  add constraint profiles_role_check
  check (role in ('visitor', 'student', 'family', 'admin'));

-- Family routes (idempotent)
insert into app_routes (id, title_en, title_ar, summary_en, summary_ar, route_kind, accent_color, target_role, trip_type, min_stops, max_stops, preferred_duration, preferred_budget, is_active) values
  ('family_auto', 'Family Route', 'مسار العائلة', 'Easy-paced route with family-friendly stops in Jericho.', 'مسار مريح بمحطات مناسبة للعائلة في أريحا.', 'family-route', '#34D399', 'family', 'family', 3, 4, 'half_day', 'medium', true),
  ('family_short', 'Quick Family Loop', 'حلقة عائلية سريعة', 'A shorter loop for families with limited time.', 'حلقة أقصر للعائلات أصحاب الوقت المحدود.', 'quick-route', '#A78BFA', 'family', 'quick', 2, 3, 'short', 'low', true)
on conflict (id) do update set
  target_role = excluded.target_role,
  trip_type = excluded.trip_type,
  is_active = true;

insert into app_route_landmarks (route_id, landmark_slug, position, expected_duration_minutes, expected_crowd) values
  ('family_auto', 'old-city-jericho', 1, 40, 'high'),
  ('family_auto', 'tell-al-sultan', 2, 45, 'medium'),
  ('family_auto', 'hisham-palace', 3, 60, 'medium'),
  ('family_short', 'old-city-jericho', 1, 30, 'high'),
  ('family_short', 'tell-al-sultan', 2, 40, 'medium')
on conflict (route_id, landmark_slug) do nothing;

-- Deactivate transit/provider routes from active planning (optional cleanup)
update app_routes set is_active = false
where target_role in ('transit', 'provider');
