-- Additional route variants for more plan diversity
-- Run after planning_schema.sql and core_roles_setup.sql

insert into app_routes (id, title_en, title_ar, summary_en, summary_ar, route_kind, accent_color, target_role, trip_type, min_stops, max_stops, preferred_duration, preferred_budget, is_active) values
  ('visitor_heritage', 'Heritage Deep Dive', 'غوص تراثي', 'Archaeology-focused loop through Jericho''s oldest sites.', 'حلقة تركز على الآثار في أقدم مواقع أريحا.', 'heritage-route', '#38BDF8', 'visitor', 'heritage', 3, 5, 'half_day', 'medium', true),
  ('visitor_cultural', 'Cultural Walk', 'جولة ثقافية', 'Old city life, markets, and local culture.', 'حياة المدينة القديمة والأسواق والثقافة المحلية.', 'cultural-route', '#A78BFA', 'visitor', 'cultural', 3, 4, 'half_day', 'low', true),
  ('visitor_full', 'Full Day Explorer', 'مستكشف يوم كامل', 'Extended route covering major Jericho highlights.', 'مسار ممتد يغطي أبرز معالم أريحا.', 'visitor-route', '#4FD1C5', 'visitor', 'balanced', 4, 6, 'full_day', 'flexible', true),
  ('student_cultural', 'Cultural Study Walk', 'جولة دراسية ثقافية', 'Old city and Tell es-Sultan with learning focus.', 'المدينة القديمة وتل السلطان بتركيز تعليمي.', 'student-route', '#A78BFA', 'student', 'cultural', 3, 4, 'half_day', 'low', true),
  ('student_full', 'Full Study Day', 'يوم دراسي كامل', 'Comprehensive educational circuit.', 'دائرة تعليمية شاملة.', 'student-route', '#7DD3FC', 'student', 'educational', 4, 5, 'full_day', 'medium', true),
  ('family_scenic', 'Family Scenic Loop', 'حلقة عائلية سياحية', 'Easy viewpoints and open sites for families.', 'إطلالات سهلة ومواقع مفتوحة للعائلات.', 'family-route', '#F59E0B', 'family', 'scenic', 3, 4, 'half_day', 'medium', true),
  ('family_cultural', 'Family Old City', 'عائلة المدينة القديمة', 'Short cultural walk suitable for children.', 'جولة ثقافية قصيرة مناسبة للأطفال.', 'family-route', '#34D399', 'family', 'cultural', 2, 3, 'short', 'low', true)
on conflict (id) do update set is_active = true, trip_type = excluded.trip_type, target_role = excluded.target_role;

insert into app_route_landmarks (route_id, landmark_slug, position, expected_duration_minutes, expected_crowd) values
  ('visitor_heritage', 'tell-al-sultan', 1, 60, 'medium'),
  ('visitor_heritage', 'hisham-palace', 2, 75, 'low'),
  ('visitor_heritage', 'hisham-bathhouse', 3, 35, 'low'),
  ('visitor_heritage', 'monastery-st-george', 4, 45, 'low'),
  ('visitor_cultural', 'old-city-jericho', 1, 45, 'high'),
  ('visitor_cultural', 'tell-al-sultan', 2, 50, 'medium'),
  ('visitor_cultural', 'hisham-palace', 3, 60, 'medium'),
  ('visitor_full', 'tell-al-sultan', 1, 50, 'medium'),
  ('visitor_full', 'old-city-jericho', 2, 40, 'high'),
  ('visitor_full', 'hisham-palace', 3, 70, 'medium'),
  ('visitor_full', 'mount-of-temptation', 4, 60, 'medium'),
  ('visitor_full', 'monastery-st-george', 5, 40, 'low'),
  ('student_cultural', 'old-city-jericho', 1, 45, 'high'),
  ('student_cultural', 'tell-al-sultan', 2, 60, 'medium'),
  ('student_cultural', 'hisham-bathhouse', 3, 30, 'low'),
  ('student_full', 'tell-al-sultan', 1, 60, 'medium'),
  ('student_full', 'hisham-palace', 2, 80, 'low'),
  ('student_full', 'hisham-bathhouse', 3, 30, 'low'),
  ('student_full', 'old-city-jericho', 4, 40, 'high'),
  ('student_full', 'monastery-st-george', 5, 45, 'low'),
  ('family_scenic', 'mount-of-temptation', 1, 50, 'medium'),
  ('family_scenic', 'old-city-jericho', 2, 35, 'high'),
  ('family_scenic', 'tell-al-sultan', 3, 40, 'medium'),
  ('family_cultural', 'old-city-jericho', 1, 40, 'high'),
  ('family_cultural', 'tell-al-sultan', 2, 45, 'medium')
on conflict (route_id, landmark_slug) do nothing;
