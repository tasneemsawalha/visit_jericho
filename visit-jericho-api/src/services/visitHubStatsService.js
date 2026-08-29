async function getVisitHubStats(supabaseAdmin, profile) {
  if (!supabaseAdmin || !profile?.id) {
    return emptyStats(profile?.role || 'visitor');
  }

  const role = String(profile.role || 'visitor').toLowerCase();
  const city = profile.city || '';
  const country = profile.country || '';
  const destinationSlug = profile.destination_slug || 'jericho-palestine';

  const [
    routesRes,
    savedPlansRes,
    generationLogRes,
    landmarksRes,
    activitiesRes,
    reviewsRes,
  ] = await Promise.all([
    supabaseAdmin
      .from('app_routes')
      .select('id', { count: 'exact', head: true })
      .eq('is_active', true)
      .eq('destination_slug', destinationSlug)
      .or(`target_role.eq.${role},target_role.eq.all`),
    supabaseAdmin
      .from('trip_plans')
      .select('id', { count: 'exact', head: true })
      .eq('profile_id', profile.id)
      .eq('destination_slug', destinationSlug),
    supabaseAdmin
      .from('plan_generation_log')
      .select('id', { count: 'exact', head: true })
      .eq('profile_id', profile.id),
    supabaseAdmin
      .from('landmarks')
      .select('id', { count: 'exact', head: true })
      .eq('is_active', true)
      .eq('destination_slug', destinationSlug),
    supabaseAdmin
      .from('activities')
      .select('id', { count: 'exact', head: true })
      .eq('is_active', true)
      .eq('destination_slug', destinationSlug),
    supabaseAdmin
      .from('reviews')
      .select('id', { count: 'exact', head: true })
      .eq('profile_id', profile.id),
  ]);

  const cityLandmarksRes = await supabaseAdmin
    .from('landmarks')
    .select('id', { count: 'exact', head: true })
    .eq('is_active', true)
    .eq('destination_slug', destinationSlug);

  return {
    role,
    city,
    country,
    routes: routesRes.count ?? 0,
    savedPlans: savedPlansRes.count ?? 0,
    generatedPlans: generationLogRes.count ?? 0,
    landmarks: landmarksRes.count ?? 0,
    landmarksInArea: cityLandmarksRes.count ?? landmarksRes.count ?? 0,
    activities: activitiesRes.count ?? 0,
    reviews: reviewsRes.count ?? 0,
  };
}

function emptyStats(role) {
  return {
    role,
    city: '',
    country: '',
    routes: 0,
    savedPlans: 0,
    generatedPlans: 0,
    landmarks: 0,
    landmarksInArea: 0,
    activities: 0,
    reviews: 0,
  };
}

async function getLandmarkBySlug(supabaseAdmin, slug) {
  if (!supabaseAdmin || !slug) return null;

  const { data: landmark, error } = await supabaseAdmin
    .from('landmarks')
    .select(`
      *,
      landmark_interests ( interest_slug, weight, interests ( slug, title_en, title_ar, category ) ),
      activities ( id, slug, title_en, title_ar, description_en, description_ar, activity_type, duration_minutes, cost_min, cost_max, effort, icon, budget_tier, is_active )
    `)
    .eq('slug', slug)
    .eq('is_active', true)
    .maybeSingle();

  if (error || !landmark) return null;

  const { data: reviews } = await supabaseAdmin
    .from('reviews')
    .select('rating')
    .eq('landmark_id', landmark.id);

  const ratings = (reviews || []).map((r) => r.rating).filter(Boolean);
  const avgRating = ratings.length
    ? Math.round((ratings.reduce((a, b) => a + b, 0) / ratings.length) * 10) / 10
    : null;

  const activeActivities = (landmark.activities || []).filter((a) => a.is_active !== false);

  return {
    id: landmark.id,
    slug: landmark.slug,
    title: landmark.title_en,
    titleAr: landmark.title_ar || '',
    description: landmark.description_en || '',
    descriptionAr: landmark.description_ar || '',
    label: landmark.label_en || landmark.category || '',
    labelAr: landmark.label_ar || '',
    lat: landmark.latitude,
    lng: landmark.longitude,
    imageUrl: landmark.image_url || null,
    galleryUrls: Array.isArray(landmark.gallery_urls)
      ? landmark.gallery_urls.filter(Boolean)
      : landmark.image_url
        ? [landmark.image_url]
        : [],
    category: landmark.category,
    tripTypes: landmark.trip_types || [],
    budgetTier: landmark.budget_tier,
    entryCostMin: landmark.entry_cost_min,
    entryCostMax: landmark.entry_cost_max,
    visitEffort: landmark.visit_effort,
    typicalDurationMinutes: landmark.typical_duration_minutes,
    audioEn: landmark.audio_en_url,
    audioAr: landmark.audio_ar_url,
    city: landmark.city,
    country: landmark.country,
    interests: (landmark.landmark_interests || []).map((li) => ({
      slug: li.interest_slug,
      title: li.interests?.title_en || li.interest_slug,
      titleAr: li.interests?.title_ar || '',
      weight: li.weight,
    })),
    activities: activeActivities.map((a) => ({
      slug: a.slug,
      title: a.title_en,
      titleAr: a.title_ar || '',
      description: a.description_en || '',
      descriptionAr: a.description_ar || '',
      type: a.activity_type,
      durationMinutes: a.duration_minutes,
      costMin: a.cost_min,
      costMax: a.cost_max,
      effort: a.effort,
      icon: a.icon,
      budgetTier: a.budget_tier,
    })),
    reviewCount: ratings.length,
    averageRating: avgRating,
  };
}

module.exports = { getVisitHubStats, getLandmarkBySlug };
