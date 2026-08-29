-- Routes for family, transit, and provider roles

insert into app_routes (id, title_en, title_ar, summary_en, summary_ar, route_kind, accent_color, target_role, trip_type, min_stops, max_stops, preferred_duration, preferred_budget, is_active) values
  ('family_auto', 'Family Route', 'مسار العائلة', 'Easy-paced route with family-friendly stops in Jericho.', 'مسار مريح بمحطات مناسبة للعائلة في أريحا.', 'family-route', '#34D399', 'family', 'family', 3, 4, 'half_day', 'medium', true),
  ('family_short', 'Quick Family Loop', 'حلقة عائلية سريعة', 'A shorter loop for families with limited time.', 'حلقة أقصر للعائلات أصحاب الوقت المحدود.', 'quick-route', '#A78BFA', 'family', 'quick', 2, 3, 'short', 'low', true),
  ('transit_auto', 'Transit Highlights', 'أبرز المعالم للترانزيت', 'Compact highlights for travelers passing through Jericho.', 'أبرز المعالم للمسافرين العابرين من أريحا.', 'transit-route', '#4FD1C5', 'transit', 'quick', 2, 3, 'short', 'low', true),
  ('transit_scenic', 'Transit Scenic Stop', 'توقف سياحي للترانزيت', 'One scenic viewpoint plus a quick heritage stop.', 'إطلالة سياحية وتوقف تراثي سريع.', 'scenic-route', '#F59E0B', 'transit', 'scenic', 2, 3, 'short', 'medium', true),
  ('provider_auto', 'Guide Route', 'مسار المرشد', 'Standard guided loop covering key Jericho sites.', 'مسار إرشادي يغطي أهم مواقع أريحا.', 'provider-route', '#38BDF8', 'provider', 'balanced', 3, 5, 'half_day', 'flexible', true)
on conflict (id) do nothing;

insert into app_route_landmarks (route_id, landmark_slug, position, expected_duration_minutes, expected_crowd) values
  ('family_auto', 'old-city-jericho', 1, 40, 'high'),
  ('family_auto', 'tell-al-sultan', 2, 45, 'medium'),
  ('family_auto', 'hisham-palace', 3, 60, 'medium'),
  ('family_short', 'old-city-jericho', 1, 30, 'high'),
  ('family_short', 'tell-al-sultan', 2, 40, 'medium'),
  ('transit_auto', 'tell-al-sultan', 1, 40, 'medium'),
  ('transit_auto', 'old-city-jericho', 2, 25, 'high'),
  ('transit_scenic', 'mount-of-temptation', 1, 60, 'medium'),
  ('transit_scenic', 'tell-al-sultan', 2, 40, 'medium'),
  ('provider_auto', 'tell-al-sultan', 1, 60, 'medium'),
  ('provider_auto', 'hisham-palace', 2, 90, 'low'),
  ('provider_auto', 'old-city-jericho', 3, 40, 'high'),
  ('provider_auto', 'monastery-st-george', 4, 45, 'low')
on conflict (route_id, landmark_slug) do nothing;

-- Real landmark image URLs (Wikimedia Commons — verified paths)
update landmarks set image_url = case slug
  when 'tell-al-sultan' then 'https://upload.wikimedia.org/wikipedia/commons/3/31/Tell_es-Sultan.jpg'
  when 'hisham-palace' then 'https://upload.wikimedia.org/wikipedia/commons/9/9e/Jericho-Hishams-Palace-K-111.jpg'
  when 'monastery-st-george' then 'https://upload.wikimedia.org/wikipedia/commons/d/d4/Palestine%2C_Wadi_Qelt%2C_Saint_George_Monastery_%287%29.jpg'
  when 'mount-of-temptation' then 'https://upload.wikimedia.org/wikipedia/commons/f/f6/Mount_of_Temptation_Monastery%2C_Jericho_-_panoramio.jpg'
  when 'old-city-jericho' then 'https://upload.wikimedia.org/wikipedia/commons/8/81/Zacchaeus_Sycamore_Tree_in_Jericho_1517_%28511062591%29.jpg'
  when 'hisham-bathhouse' then 'https://upload.wikimedia.org/wikipedia/commons/c/c7/Jericho-Hishams-Palace-K-210.jpg'
  else image_url
end
where slug in ('tell-al-sultan','hisham-palace','monastery-st-george','mount-of-temptation','old-city-jericho','hisham-bathhouse');
