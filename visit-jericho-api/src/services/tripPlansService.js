async function listTripPlans(supabaseAdmin, profileId, destinationSlug) {
  const { data, error } = await supabaseAdmin
    .from('trip_plans')
    .select(`
      id,
      title,
      notes,
      created_at,
      trip_plan_landmarks (
        position,
        notes,
        landmarks (
          id, slug, title_en, title_ar, latitude, longitude, image_url
        )
      )
    `)
    .eq('profile_id', profileId)
    .eq('destination_slug', destinationSlug)
    .order('created_at', { ascending: false });

  if (error) throw error;

  return (data || []).map((plan) => ({
    id: plan.id,
    title: plan.title,
    notes: plan.notes,
    createdAt: plan.created_at,
    landmarks: (plan.trip_plan_landmarks || [])
      .sort((a, b) => a.position - b.position)
      .map((row) => ({
        position: row.position,
        notes: row.notes,
        slug: row.landmarks?.slug,
        title: row.landmarks?.title_en,
        titleAr: row.landmarks?.title_ar,
        lat: row.landmarks?.latitude,
        lng: row.landmarks?.longitude,
        imageUrl: row.landmarks?.image_url,
      })),
  }));
}

async function saveTripPlan(supabaseAdmin, profileId, destinationSlug, payload) {
  const title = String(payload.title || 'Visit Plan').trim();
  const notes = payload.notes ? String(payload.notes).trim() : null;
  const routeId = payload.routeId ? String(payload.routeId) : null;
  const landmarkSlugs = Array.isArray(payload.landmarkSlugs)
    ? payload.landmarkSlugs.map((s) => String(s).trim()).filter(Boolean)
    : [];

  if (!landmarkSlugs.length) {
    const err = new Error('At least one landmark is required to save a plan');
    err.status = 400;
    throw err;
  }

  const { data: landmarks, error: lmError } = await supabaseAdmin
    .from('landmarks')
    .select('id, slug')
    .in('slug', landmarkSlugs)
    .eq('destination_slug', destinationSlug)
    .eq('is_active', true);

  if (lmError) throw lmError;

  const slugToId = new Map((landmarks || []).map((lm) => [lm.slug, lm.id]));
  const orderedIds = landmarkSlugs
    .map((slug) => slugToId.get(slug))
    .filter(Boolean);

  if (!orderedIds.length) {
    const err = new Error('No valid landmarks found for this plan');
    err.status = 400;
    throw err;
  }

  const planNotes = [notes, routeId ? `route:${routeId}` : null].filter(Boolean).join(' | ') || null;

  const { data: plan, error: planError } = await supabaseAdmin
    .from('trip_plans')
    .insert({ profile_id: profileId, destination_slug: destinationSlug, title, notes: planNotes })
    .select('id, title, notes, created_at')
    .single();

  if (planError) throw planError;

  const rows = orderedIds.map((landmarkId, index) => ({
    trip_plan_id: plan.id,
    landmark_id: landmarkId,
    position: index + 1,
  }));

  const { error: linkError } = await supabaseAdmin
    .from('trip_plan_landmarks')
    .insert(rows);

  if (linkError) throw linkError;

  return {
    id: plan.id,
    title: plan.title,
    notes: plan.notes,
    createdAt: plan.created_at,
    landmarkCount: orderedIds.length,
  };
}

async function deleteTripPlan(supabaseAdmin, profileId, planId) {
  const { data: existing } = await supabaseAdmin
    .from('trip_plans')
    .select('id')
    .eq('id', planId)
    .eq('profile_id', profileId)
    .maybeSingle();

  if (!existing) {
    const err = new Error('Plan not found');
    err.status = 404;
    throw err;
  }

  await supabaseAdmin.from('trip_plan_landmarks').delete().eq('trip_plan_id', planId);
  const { error } = await supabaseAdmin.from('trip_plans').delete().eq('id', planId);
  if (error) throw error;
  return { deleted: true };
}

module.exports = { listTripPlans, saveTripPlan, deleteTripPlan };
