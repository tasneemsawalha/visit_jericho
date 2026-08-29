const express = require('express');
const { requireAdmin } = require('../middleware/adminAuth');
const { friendlyAdminError } = require('../utils/adminErrors');
const {
  upload: landmarkUpload,
  uploadFileToSupabase,
  uploadFilesToSupabase,
} = require('../services/landmarkPhotosService');


const {
  listGuidesForAdmin,
  getGuidePlansForAdmin,
  approveGuide,
  rejectGuide,
  listBookingsForAdmin,
  assignGuideByAdmin,
} = require('../services/guideService');


const {
  sendPushToProfile,
} = require('../services/pushNotificationService');

const router = express.Router();

router.use(requireAdmin);

function pickBody(body, keys) {
  const out = {};
  for (const key of keys) {
    if (body[key] !== undefined) out[key] = body[key];
  }
  return out;
}

function parseNumber(value, fallback = 0) {
  const num = Number(value);
  return Number.isFinite(num) ? num : fallback;
}

function parseStringArray(value) {
  if (Array.isArray(value)) return value.map(String).filter(Boolean);
  if (typeof value === 'string') {
    return value
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);
  }
  return [];
}

function sendBadRequest(res, error) {
  const message = typeof error === 'string' ? error : error?.message;
  return res.status(400).json({ error: friendlyAdminError(message) });
}

async function getActiveDestination(db, rawSlug) {
  const slug = String(rawSlug || '').trim();
  if (!slug) return { error: 'destination_slug is required' };

  const { data, error } = await db
    .from('destinations')
    .select('slug,city,city_ar,country,country_ar,title_en,title_ar,center_latitude,center_longitude,is_active')
    .eq('slug', slug)
    .maybeSingle();

  if (error) return { error };
  if (!data) return { error: 'destination not found' };
  if (data.is_active === false) return { error: 'destination is inactive' };
  return { destination: data };
}

async function validateLandmarkDestination(db, landmarkIdOrSlug, destinationSlug, useId = false) {
  if (!landmarkIdOrSlug) return { landmark: null };
  let query = db.from('landmarks').select('id,slug,destination_slug');
  query = useId ? query.eq('id', landmarkIdOrSlug) : query.eq('slug', landmarkIdOrSlug);
  const { data, error } = await query.maybeSingle();
  if (error) return { error };
  if (!data) return { error: 'linked landmark not found' };
  if (String(data.destination_slug) !== String(destinationSlug)) {
    return { error: 'linked landmark belongs to another destination' };
  }
  return { landmark: data };
}

// ---------------------------------------------------------------------------
// Overview
// ---------------------------------------------------------------------------
router.get('/overview', async (req, res) => {
  const db = req.supabaseAdmin;
  const destinationSlug = String(
    req.query.destination_slug || 'jericho-palestine'
  ).trim();

  try {
    const [
      landmarks,
      routes,
      activities,
      services,
      users,
      reviews,
      pendingVendors,
      approvedGuides,
      quizzes,
    ] = await Promise.all([
      db.from('landmarks').select('id', { count: 'exact', head: true })
        .eq('destination_slug', destinationSlug),
      db.from('app_routes').select('id', { count: 'exact', head: true })
        .eq('destination_slug', destinationSlug),
      db.from('activities').select('id', { count: 'exact', head: true })
        .eq('destination_slug', destinationSlug),
      db.from('essential_services').select('id', { count: 'exact', head: true })
        .eq('destination_slug', destinationSlug),
      db.from('profiles').select('id', { count: 'exact', head: true })
        .eq('destination_slug', destinationSlug),
      db.from('reviews')
        .select('id,landmarks!inner(destination_slug)', { count: 'exact', head: true })
        .eq('landmarks.destination_slug', destinationSlug),
      // Count every vendor item that currently needs admin review:
      // 1) a new shop with status=pending
      // 2) an already-approved shop with pending changes
      db.from('vendor_shops').select('id', { count: 'exact', head: true })
        .eq('destination_slug', destinationSlug)
        .or('status.eq.pending,has_pending_review.eq.true'),
      db.from('profiles').select('id', { count: 'exact', head: true })
        .eq('destination_slug', destinationSlug)
        .eq('role', 'guide'),
      db.from('landmark_quizzes')
        .select('id,landmarks!inner(destination_slug)', { count: 'exact', head: true })
        .eq('landmarks.destination_slug', destinationSlug),
    ]);

    const responses = [
      landmarks, routes, activities, services, users,
      reviews, pendingVendors, approvedGuides, quizzes,
    ];
    const failed = responses.find((item) => item.error);
    if (failed?.error) return sendBadRequest(res, failed.error);

    return res.status(200).json({
      overview: {
        landmarks: landmarks.count || 0,
        routes: routes.count || 0,
        activities: activities.count || 0,
        essentialServices: services.count || 0,
        users: users.count || 0,
        reviews: reviews.count || 0,
        pendingVendorShops: pendingVendors.count || 0,
        approvedGuides: approvedGuides.count || 0,
        quizzes: quizzes.count || 0,
      },
    });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// ---------------------------------------------------------------------------
// Analytics
// ---------------------------------------------------------------------------
const { getAdminAnalytics } = require('../services/adminAnalyticsService');
const {
  listShopsForAdmin,
  approveShop,
  rejectShop,
  suspendShop,
  adminUpdateShop,
  deleteShop,
  listProductsForShop,
  deleteProduct,
  countPendingShops,
  mapShopRow,
} = require('../services/vendorShopsService');

router.get('/analytics', async (req, res) => {
  const destinationSlug = String(
    req.query.destination_slug || 'jericho-palestine'
  ).trim();

  try {
    const analytics = await getAdminAnalytics(
      req.supabaseAdmin,
      destinationSlug
    );
    return res.status(200).json({ analytics });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// ---------------------------------------------------------------------------
// Landmark image uploads
// ---------------------------------------------------------------------------
router.post('/upload/landmark-image', (req, res) => {
  landmarkUpload.single('image')(req, res, async (err) => {
    if (err) return sendBadRequest(res, err.message);
    if (!req.file) return sendBadRequest(res, 'No image file provided');

    try {
      const uploaded = await uploadFileToSupabase(req.file);
      return res.status(201).json({
        url: uploaded.url,
        storagePath: uploaded.storagePath,
      });
    } catch (uploadError) {
      return sendBadRequest(res, uploadError);
    }
  });
});

router.post('/upload/landmark-images', (req, res) => {
  landmarkUpload.array('images', 6)(req, res, async (err) => {
    if (err) return sendBadRequest(res, err.message);

    const files = req.files || [];
    if (!files.length) {
      return sendBadRequest(res, 'No image files provided');
    }

    try {
      const uploaded = await uploadFilesToSupabase(files);
      return res.status(201).json({
        urls: uploaded.map((item) => item.url),
        storagePaths: uploaded.map((item) => item.storagePath),
      });
    } catch (uploadError) {
      return sendBadRequest(res, uploadError);
    }
  });
});

// ---------------------------------------------------------------------------
// Landmarks
// ---------------------------------------------------------------------------
router.get('/landmarks', async (req, res) => {
  const db = req.supabaseAdmin;
  const search = String(req.query.search || '').trim();
  const destinationSlug = String(
  req.query.destination_slug || 'jericho-palestine'
).trim();
  try {
    let query = db
      .from('landmarks')
      .select(
        'id,slug,title_en,title_ar,latitude,longitude,category,budget_tier,entry_cost_min,entry_cost_max,is_active,priority_score,city,destination_slug'
      )
      .eq('destination_slug', destinationSlug)
      .order('priority_score', { ascending: false });

    if (search) {
      query = query.or(
        `slug.ilike.%${search}%,title_en.ilike.%${search}%,title_ar.ilike.%${search}%`
      );
    }

    const { data, error } = await query;
    if (error) return sendBadRequest(res, error);
    return res.status(200).json({ landmarks: data || [] });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/landmarks/:slug', async (req, res) => {
  const db = req.supabaseAdmin;
  try {
    const { data, error } = await db
      .from('landmarks')
      .select('*')
      .eq('slug', req.params.slug)
      .maybeSingle();
    if (error) return sendBadRequest(res, error);
    if (!data) return res.status(404).json({ error: 'landmark not found' });
    return res.status(200).json({ landmark: data });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post('/landmarks', async (req, res) => {
  const db = req.supabaseAdmin;
  const body = req.body || {};
  const slug = String(body.slug || '').trim();
  if (!slug || !body.title_en) {
    return sendBadRequest(res, 'slug and title_en are required');
  }

  const destinationResult = await getActiveDestination(db, body.destination_slug);
  if (destinationResult.error) return sendBadRequest(res, destinationResult.error);
  const destination = destinationResult.destination;

  const payload = {
    slug,
    title_en: String(body.title_en).trim(),
    title_ar: body.title_ar || null,
    description_en: body.description_en || null,
    description_ar: body.description_ar || null,
    latitude: parseNumber(body.latitude, destination.center_latitude),
    longitude: parseNumber(body.longitude, destination.center_longitude),
    image_url: body.image_url || null,
    gallery_urls: parseStringArray(body.gallery_urls),
    destination_slug: destination.slug,
    city: destination.city || destination.title_en,
    country: destination.country || 'Palestine',
    category: body.category || 'cultural',
    trip_types: parseStringArray(body.trip_types),
    budget_tier: body.budget_tier || 'medium',
    entry_cost_min: parseNumber(body.entry_cost_min, 0),
    entry_cost_max: parseNumber(body.entry_cost_max, 0),
    visit_effort: body.visit_effort || 'easy',
    typical_duration_minutes: parseInt(body.typical_duration_minutes, 10) || 30,
    priority_score: parseInt(body.priority_score, 10) || 50,
    audio_en_url: body.audio_en_url || null,
    audio_ar_url: body.audio_ar_url || null,
    label_en: body.label_en || null,
    label_ar: body.label_ar || null,
    is_active: body.is_active !== false,
  };

  try {
    const { data, error } = await db.from('landmarks').insert(payload).select('*').single();
    if (error) return sendBadRequest(res, error);
    return res.status(201).json({ landmark: data });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.patch('/landmarks/:slug', async (req, res) => {
  const db = req.supabaseAdmin;
  const body = req.body || {};
  const allowed = [
    'title_en', 'title_ar', 'description_en', 'description_ar',
    'latitude', 'longitude', 'image_url', 'gallery_urls', 'destination_slug', 'city', 'country',
    'category', 'trip_types', 'budget_tier', 'entry_cost_min', 'entry_cost_max',
    'visit_effort', 'typical_duration_minutes', 'priority_score',
    'audio_en_url', 'audio_ar_url', 'label_en', 'label_ar', 'is_active',
  ];
  const payload = pickBody(body, allowed);

  if (payload.trip_types !== undefined) payload.trip_types = parseStringArray(payload.trip_types);
  if (payload.gallery_urls !== undefined) payload.gallery_urls = parseStringArray(payload.gallery_urls);
  if (payload.latitude !== undefined) payload.latitude = parseNumber(payload.latitude);
  if (payload.longitude !== undefined) payload.longitude = parseNumber(payload.longitude);
  if (payload.entry_cost_min !== undefined) payload.entry_cost_min = parseNumber(payload.entry_cost_min);
  if (payload.entry_cost_max !== undefined) payload.entry_cost_max = parseNumber(payload.entry_cost_max);
  if (payload.typical_duration_minutes !== undefined) {
    payload.typical_duration_minutes = parseInt(payload.typical_duration_minutes, 10) || 30;
  }
  if (payload.priority_score !== undefined) {
    payload.priority_score = parseInt(payload.priority_score, 10) || 50;
  }

  if (payload.destination_slug !== undefined) {
    const destinationResult = await getActiveDestination(db, payload.destination_slug);
    if (destinationResult.error) return sendBadRequest(res, destinationResult.error);
    const destination = destinationResult.destination;
    payload.destination_slug = destination.slug;
    payload.city = destination.city || destination.title_en;
    payload.country = destination.country || 'Palestine';
  }

  if (!Object.keys(payload).length) {
    return sendBadRequest(res, 'no valid fields to update');
  }

  try {
    const { data, error } = await db
      .from('landmarks')
      .update(payload)
      .eq('slug', req.params.slug)
      .select('*')
      .maybeSingle();
    if (error) return sendBadRequest(res, error);
    if (!data) return res.status(404).json({ error: 'landmark not found' });
    return res.status(200).json({ landmark: data });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.delete('/landmarks/:slug', async (req, res) => {
  const db = req.supabaseAdmin;
  try {
    const { error } = await db.from('landmarks').delete().eq('slug', req.params.slug);
    if (error) return sendBadRequest(res, error);
    return res.status(200).json({ ok: true });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// ---------------------------------------------------------------------------
// Routes
// ---------------------------------------------------------------------------
router.get('/routes', async (req, res) => {
  const db = req.supabaseAdmin;
  const destinationSlug = String(
    req.query.destination_slug || 'jericho-palestine'
  ).trim();

  try {
    const { data, error } = await db
      .from('app_routes')
      .select(
        'id,title_en,title_ar,summary_en,target_role,trip_type,min_stops,max_stops,preferred_duration,preferred_budget,accent_color,is_active,destination_slug'
      )
      .eq('destination_slug', destinationSlug)
      .order('target_role')
      .order('id');

    if (error) return sendBadRequest(res, error);
    return res.status(200).json({ routes: data || [] });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/routes/:id', async (req, res) => {
  const db = req.supabaseAdmin;
  try {
    const { data: route, error } = await db
      .from('app_routes')
      .select('*')
      .eq('id', req.params.id)
      .maybeSingle();
    if (error) return sendBadRequest(res, error);
    if (!route) return res.status(404).json({ error: 'route not found' });

    const { data: links } = await db
      .from('app_route_landmarks')
      .select('id,landmark_slug,position,best_visit_time,expected_duration_minutes,expected_crowd')
      .eq('route_id', req.params.id)
      .order('position');

    return res.status(200).json({ route, landmarks: links || [] });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post('/routes', async (req, res) => {
  const db = req.supabaseAdmin;
  const body = req.body || {};
  const id = String(body.id || '').trim();
  if (!id || !body.title_en || !body.title_ar) {
    return sendBadRequest(res, 'id, title_en, and title_ar are required');
  }

  const destinationResult = await getActiveDestination(db, body.destination_slug);
  if (destinationResult.error) return sendBadRequest(res, destinationResult.error);

  const payload = {
    id,
    destination_slug: destinationResult.destination.slug,
    title_en: String(body.title_en).trim(),
    title_ar: String(body.title_ar).trim(),
    summary_en: body.summary_en || '',
    summary_ar: body.summary_ar || '',
    route_kind: body.route_kind || 'visitor-route',
    accent_color: body.accent_color || '#4FD1C5',
    target_role: body.target_role || 'visitor',
    trip_type: body.trip_type || 'balanced',
    min_stops: parseInt(body.min_stops, 10) || 2,
    max_stops: parseInt(body.max_stops, 10) || 5,
    preferred_duration: body.preferred_duration || 'half_day',
    preferred_budget: body.preferred_budget || 'medium',
    is_active: body.is_active !== false,
  };

  try {
    const { data, error } = await db.from('app_routes').insert(payload).select('*').single();
    if (error) return sendBadRequest(res, error);
    return res.status(201).json({ route: data });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.patch('/routes/:id', async (req, res) => {
  const db = req.supabaseAdmin;
  const body = req.body || {};
  const allowed = [
    'destination_slug', 'title_en', 'title_ar', 'summary_en', 'summary_ar',
    'route_kind', 'accent_color', 'target_role', 'trip_type', 'min_stops',
    'max_stops', 'preferred_duration', 'preferred_budget', 'is_active',
  ];
  const payload = pickBody(body, allowed);
  if (payload.min_stops !== undefined) payload.min_stops = parseInt(payload.min_stops, 10) || 2;
  if (payload.max_stops !== undefined) payload.max_stops = parseInt(payload.max_stops, 10) || 5;

  if (payload.destination_slug !== undefined) {
    const destinationResult = await getActiveDestination(db, payload.destination_slug);
    if (destinationResult.error) return sendBadRequest(res, destinationResult.error);
    const destination = destinationResult.destination;
    payload.destination_slug = destination.slug;
    payload.city = destination.city || destination.title_en;
    payload.country = destination.country || 'Palestine';
  }

  if (!Object.keys(payload).length) {
    return sendBadRequest(res, 'no valid fields to update');
  }

  try {
    const { data, error } = await db
      .from('app_routes')
      .update(payload)
      .eq('id', req.params.id)
      .select('*')
      .maybeSingle();
    if (error) return sendBadRequest(res, error);
    if (!data) return res.status(404).json({ error: 'route not found' });
    return res.status(200).json({ route: data });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.delete('/routes/:id', async (req, res) => {
  const db = req.supabaseAdmin;
  try {
    const { error } = await db.from('app_routes').delete().eq('id', req.params.id);
    if (error) return sendBadRequest(res, error);
    return res.status(200).json({ ok: true });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.put('/routes/:id/landmarks', async (req, res) => {
  const db = req.supabaseAdmin;
  const items = Array.isArray(req.body?.landmarks) ? req.body.landmarks : null;
  if (!items) return sendBadRequest(res, 'landmarks array required');

  try {
    const { data: route, error: routeError } = await db
      .from('app_routes')
      .select('id,destination_slug')
      .eq('id', req.params.id)
      .maybeSingle();
    if (routeError) return sendBadRequest(res, routeError);
    if (!route) return res.status(404).json({ error: 'route not found' });

    for (const item of items) {
      const landmarkSlug = String(item.landmark_slug || item.landmarkSlug || '').trim();
      if (!landmarkSlug) continue;
      const landmarkResult = await validateLandmarkDestination(
        db,
        landmarkSlug,
        route.destination_slug,
      );
      if (landmarkResult.error) return sendBadRequest(res, landmarkResult.error);
    }

    const { error: delError } = await db
      .from('app_route_landmarks')
      .delete()
      .eq('route_id', req.params.id);
    if (delError) return sendBadRequest(res, delError);

    if (items.length) {
      const rows = items.map((item, index) => ({
        route_id: req.params.id,
        landmark_slug: String(item.landmark_slug || item.landmarkSlug || '').trim(),
        position: parseInt(item.position, 10) || index + 1,
        best_visit_time: item.best_visit_time || item.bestVisitTime || null,
        expected_duration_minutes:
          parseInt(item.expected_duration_minutes ?? item.expectedDurationMinutes, 10) || 30,
        expected_crowd: item.expected_crowd || item.expectedCrowd || 'low',
      })).filter((row) => row.landmark_slug);

      const { error: insError } = await db.from('app_route_landmarks').insert(rows);
      if (insError) return sendBadRequest(res, insError);
    }

    const { data } = await db
      .from('app_route_landmarks')
      .select('id,landmark_slug,position,best_visit_time,expected_duration_minutes,expected_crowd')
      .eq('route_id', req.params.id)
      .order('position');

    return res.status(200).json({ landmarks: data || [] });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// ---------------------------------------------------------------------------
// Activities
// ---------------------------------------------------------------------------
router.get('/activities', async (req, res) => {
  const db = req.supabaseAdmin;
  const destinationSlug = String(
    req.query.destination_slug || 'jericho-palestine'
  ).trim();

  try {
    const { data, error } = await db
      .from('activities')
      .select(
        'id,slug,title_en,title_ar,activity_type,landmark_id,cost_min,cost_max,duration_minutes,is_active,priority_score,destination_slug'
      )
      .eq('destination_slug', destinationSlug)
      .order('priority_score', { ascending: false });

    if (error) return sendBadRequest(res, error);
    return res.status(200).json({ activities: data || [] });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/activities/:slug', async (req, res) => {
  const db = req.supabaseAdmin;
  try {
    const { data, error } = await db
      .from('activities')
      .select('*')
      .eq('slug', req.params.slug)
      .maybeSingle();
    if (error) return sendBadRequest(res, error);
    if (!data) return res.status(404).json({ error: 'activity not found' });
    return res.status(200).json({ activity: data });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post('/activities', async (req, res) => {
  const db = req.supabaseAdmin;
  const body = req.body || {};
  const slug = String(body.slug || '').trim();
  if (!slug || !body.title_en) {
    return sendBadRequest(res, 'slug and title_en are required');
  }

  const destinationResult = await getActiveDestination(db, body.destination_slug);
  if (destinationResult.error) return sendBadRequest(res, destinationResult.error);
  const destination = destinationResult.destination;

  if (body.landmark_id) {
    const landmarkResult = await validateLandmarkDestination(
      db,
      body.landmark_id,
      destination.slug,
      true,
    );
    if (landmarkResult.error) return sendBadRequest(res, landmarkResult.error);
  }

  const payload = {
    slug,
    destination_slug: destination.slug,
    title_en: String(body.title_en).trim(),
    title_ar: body.title_ar || null,
    description_en: body.description_en || null,
    description_ar: body.description_ar || null,
    landmark_id: body.landmark_id || null,
    activity_type: body.activity_type || 'visit',
    trip_types: parseStringArray(body.trip_types),
    budget_tier: body.budget_tier || 'medium',
    cost_min: parseNumber(body.cost_min, 0),
    cost_max: parseNumber(body.cost_max, 0),
    duration_minutes: parseInt(body.duration_minutes, 10) || 30,
    effort: body.effort || 'easy',
    icon: body.icon || null,
    target_roles: parseStringArray(body.target_roles || 'visitor,student,family'),
    interest_slugs: parseStringArray(body.interest_slugs),
    is_active: body.is_active !== false,
    priority_score: parseInt(body.priority_score, 10) || 50,
  };

  try {
    const { data, error } = await db.from('activities').insert(payload).select('*').single();
    if (error) return sendBadRequest(res, error);
    return res.status(201).json({ activity: data });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.patch('/activities/:slug', async (req, res) => {
  const db = req.supabaseAdmin;
  const body = req.body || {};
  const allowed = [
    'destination_slug', 'title_en', 'title_ar', 'description_en', 'description_ar', 'landmark_id',
    'activity_type', 'trip_types', 'budget_tier', 'cost_min', 'cost_max',
    'duration_minutes', 'effort', 'icon', 'target_roles', 'interest_slugs',
    'is_active', 'priority_score',
  ];
  const payload = pickBody(body, allowed);
  if (payload.trip_types !== undefined) payload.trip_types = parseStringArray(payload.trip_types);
  if (payload.target_roles !== undefined) payload.target_roles = parseStringArray(payload.target_roles);
  if (payload.interest_slugs !== undefined) payload.interest_slugs = parseStringArray(payload.interest_slugs);
  if (payload.cost_min !== undefined) payload.cost_min = parseNumber(payload.cost_min);
  if (payload.cost_max !== undefined) payload.cost_max = parseNumber(payload.cost_max);

  if (payload.destination_slug !== undefined || payload.landmark_id !== undefined) {
    let destinationSlug = payload.destination_slug;
    if (destinationSlug === undefined) {
      const { data: current, error: currentError } = await db
        .from('activities')
        .select('destination_slug')
        .eq('slug', req.params.slug)
        .maybeSingle();
      if (currentError) return sendBadRequest(res, currentError);
      if (!current) return res.status(404).json({ error: 'activity not found' });
      destinationSlug = current.destination_slug;
    } else {
      const destinationResult = await getActiveDestination(db, destinationSlug);
      if (destinationResult.error) return sendBadRequest(res, destinationResult.error);
      destinationSlug = destinationResult.destination.slug;
      payload.destination_slug = destinationSlug;
    }

    if (payload.landmark_id) {
      const landmarkResult = await validateLandmarkDestination(
        db,
        payload.landmark_id,
        destinationSlug,
        true,
      );
      if (landmarkResult.error) return sendBadRequest(res, landmarkResult.error);
    }
  }

  if (!Object.keys(payload).length) {
    return sendBadRequest(res, 'no valid fields to update');
  }

  try {
    const { data, error } = await db
      .from('activities')
      .update(payload)
      .eq('slug', req.params.slug)
      .select('*')
      .maybeSingle();
    if (error) return sendBadRequest(res, error);
    if (!data) return res.status(404).json({ error: 'activity not found' });
    return res.status(200).json({ activity: data });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.delete('/activities/:slug', async (req, res) => {
  const db = req.supabaseAdmin;
  try {
    const { error } = await db.from('activities').delete().eq('slug', req.params.slug);
    if (error) return sendBadRequest(res, error);
    return res.status(200).json({ ok: true });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// ---------------------------------------------------------------------------
// Essential services
// ---------------------------------------------------------------------------
router.get('/essential-services', async (req, res) => {
  const db = req.supabaseAdmin;
  const destinationSlug = String(
    req.query.destination_slug || 'jericho-palestine'
  ).trim();

  try {
    const { data, error } = await db
      .from('essential_services')
      .select(
        'id,slug,title_en,title_ar,service_type,latitude,longitude,city,priority,is_active,destination_slug'
      )
      .eq('destination_slug', destinationSlug)
      .order('priority', { ascending: false });

    if (error) return sendBadRequest(res, error);
    return res.status(200).json({ services: data || [] });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/essential-services/:slug', async (req, res) => {
  const db = req.supabaseAdmin;
  try {
    const { data, error } = await db
      .from('essential_services')
      .select('*')
      .eq('slug', req.params.slug)
      .maybeSingle();
    if (error) return sendBadRequest(res, error);
    if (!data) return res.status(404).json({ error: 'service not found' });
    return res.status(200).json({ service: data });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post('/essential-services', async (req, res) => {
  const db = req.supabaseAdmin;
  const body = req.body || {};
  const slug = String(body.slug || '').trim();
  if (!slug || !body.title_en || !body.service_type) {
    return sendBadRequest(res, 'slug, title_en, and service_type are required');
  }

  const destinationResult = await getActiveDestination(db, body.destination_slug);
  if (destinationResult.error) return sendBadRequest(res, destinationResult.error);
  const destination = destinationResult.destination;

  const payload = {
    slug,
    destination_slug: destination.slug,
    title_en: String(body.title_en).trim(),
    title_ar: body.title_ar || null,
    service_type: body.service_type,
    latitude: parseNumber(body.latitude, destination.center_latitude),
    longitude: parseNumber(body.longitude, destination.center_longitude),
    city: destination.city || destination.title_en,
    country: destination.country || 'Palestine',
    address_hint: body.address_hint || null,
    priority: parseInt(body.priority, 10) || 50,
    is_active: body.is_active !== false,
  };

  try {
    const { data, error } = await db.from('essential_services').insert(payload).select('*').single();
    if (error) return sendBadRequest(res, error);
    return res.status(201).json({ service: data });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.patch('/essential-services/:slug', async (req, res) => {
  const db = req.supabaseAdmin;
  const body = req.body || {};
  const allowed = [
    'destination_slug', 'title_en', 'title_ar', 'service_type', 'latitude', 'longitude',
    'city', 'country', 'address_hint', 'priority', 'is_active',
  ];
  const payload = pickBody(body, allowed);
  if (payload.latitude !== undefined) payload.latitude = parseNumber(payload.latitude);
  if (payload.longitude !== undefined) payload.longitude = parseNumber(payload.longitude);
  if (payload.priority !== undefined) payload.priority = parseInt(payload.priority, 10) || 50;

  if (payload.destination_slug !== undefined) {
    const destinationResult = await getActiveDestination(db, payload.destination_slug);
    if (destinationResult.error) return sendBadRequest(res, destinationResult.error);
    const destination = destinationResult.destination;
    payload.destination_slug = destination.slug;
    payload.city = destination.city || destination.title_en;
    payload.country = destination.country || 'Palestine';
  }

  if (!Object.keys(payload).length) {
    return sendBadRequest(res, 'no valid fields to update');
  }

  try {
    const { data, error } = await db
      .from('essential_services')
      .update(payload)
      .eq('slug', req.params.slug)
      .select('*')
      .maybeSingle();
    if (error) return sendBadRequest(res, error);
    if (!data) return res.status(404).json({ error: 'service not found' });
    return res.status(200).json({ service: data });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.delete('/essential-services/:slug', async (req, res) => {
  const db = req.supabaseAdmin;
  try {
    const { error } = await db.from('essential_services').delete().eq('slug', req.params.slug);
    if (error) return sendBadRequest(res, error);
    return res.status(200).json({ ok: true });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// ---------------------------------------------------------------------------
// Users
// ---------------------------------------------------------------------------
router.get('/users', async (req, res) => {
  const db = req.supabaseAdmin;
  const destinationSlug = String(
    req.query.destination_slug || 'jericho-palestine'
  ).trim();

  try {
    const { data, error } = await db
      .from('profiles')
      .select('id,email,full_name,role,city,country,created_at,destination_slug')
      .eq('destination_slug', destinationSlug)
      .order('created_at', { ascending: false });

    if (error) return sendBadRequest(res, error);
    return res.status(200).json({ users: data || [] });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});
router.get('/users/:id/details', async (req, res) => {
  const db = req.supabaseAdmin;
  const profileId = String(req.params.id || '').trim();

  if (!profileId) {
    return sendBadRequest(res, 'user id is required');
  }

  try {
    // Load the complete profile record.
    const { data: profile, error: profileError } = await db
      .from('profiles')
      .select('*')
      .eq('id', profileId)
      .maybeSingle();

    if (profileError) {
      return sendBadRequest(res, profileError);
    }

    if (!profile) {
      return res.status(404).json({
        error: 'user not found',
      });
    }

    // Load all related user information.
    const [
      preferencesResult,
      favoriteLandmarksResult,
      favoriteProductsResult,
      tripPlansResult,
      reviewsResult,
      generatedPlansResult,
    ] = await Promise.all([
      db
        .from('user_plan_preferences')
        .select('*')
        .eq('profile_id', profileId)
        .maybeSingle(),

      db
        .from('favorite_landmarks')
        .select(`
          id,
          landmark_id,
          created_at,
          landmarks (
            id,
            slug,
            title_en,
            title_ar,
            image_url,
            category,
            is_active
          )
        `)
        .eq('profile_id', profileId)
        .order('created_at', {
          ascending: false,
        }),

      db
  .from('favorite_products')
  .select(`
    id,
    product_id,
    created_at,
    vendor_products (
      id,
      name_en,
      name_ar,
      price,
      currency,
      image_url,
      is_available
    )
  `)
  .eq('profile_id', profileId)
  .order('created_at', {
    ascending: false,
  }),

      db
        .from('trip_plans')
        .select(`
          id,
          title,
          notes,
          created_at
        `)
        .eq('profile_id', profileId)
        .order('created_at', {
          ascending: false,
        }),

      db
        .from('reviews')
        .select(`
          id,
          rating,
          comment,
          photo_urls,
          created_at,
          landmark_id,
          landmarks (
            id,
            slug,
            title_en,
            title_ar
          )
        `)
        .eq('profile_id', profileId)
        .order('created_at', {
          ascending: false,
        }),

      db
        .from('plan_generation_log')
        .select('id', {
          count: 'exact',
          head: true,
        })
        .eq('profile_id', profileId),
    ]);

    // Optional sections should not stop the whole profile
    // from loading if one section has a database issue.
    const warnings = [];

    if (preferencesResult.error) {
      warnings.push({
        section: 'preferences',
        error: preferencesResult.error.message,
      });
    }

    if (favoriteLandmarksResult.error) {
      warnings.push({
        section: 'favoriteLandmarks',
        error: favoriteLandmarksResult.error.message,
      });
    }

    if (favoriteProductsResult.error) {
      warnings.push({
        section: 'favoriteProducts',
        error: favoriteProductsResult.error.message,
      });
    }

    if (tripPlansResult.error) {
      warnings.push({
        section: 'tripPlans',
        error: tripPlansResult.error.message,
      });
    }

    if (reviewsResult.error) {
      warnings.push({
        section: 'reviews',
        error: reviewsResult.error.message,
      });
    }

    if (generatedPlansResult.error) {
      warnings.push({
        section: 'generatedPlans',
        error: generatedPlansResult.error.message,
      });
    }

    

    const preferences =
      preferencesResult.error
        ? null
        : preferencesResult.data;

    const favoriteLandmarks =
      favoriteLandmarksResult.error
        ? []
        : favoriteLandmarksResult.data || [];

    const favoriteProducts =
      favoriteProductsResult.error
        ? []
        : favoriteProductsResult.data || [];

    const tripPlans =
      tripPlansResult.error
        ? []
        : tripPlansResult.data || [];

    const reviews =
      reviewsResult.error
        ? []
        : reviewsResult.data || [];

    const generatedPlansCount =
      generatedPlansResult.error
        ? 0
        : generatedPlansResult.count || 0;

    // Load safe authentication metadata.
    // Passwords and access tokens are never returned.
    let auth = null;

    if (profile.auth_uid) {
      const {
        data: authData,
        error: authError,
      } = await db.auth.admin.getUserById(
        profile.auth_uid
      );

      if (authError) {
        warnings.push({
          section: 'auth',
          error: authError.message,
        });
      } else if (authData?.user) {
        const authUser = authData.user;

        auth = {
          id: authUser.id,
          email: authUser.email || null,
          phone: authUser.phone || null,
          emailConfirmedAt:
            authUser.email_confirmed_at || null,
          phoneConfirmedAt:
            authUser.phone_confirmed_at || null,
          lastSignInAt:
            authUser.last_sign_in_at || null,
          createdAt:
            authUser.created_at || null,
          updatedAt:
            authUser.updated_at || null,
          bannedUntil:
            authUser.banned_until || null,
        };
      }
    }

    return res.status(200).json({
      user: profile,
      auth,
      preferences,

      favoriteLandmarks,
      favoriteProducts,
      tripPlans,
      reviews,

      statistics: {
        favoriteLandmarks:
          favoriteLandmarks.length,
        favoriteProducts:
          favoriteProducts.length,
        savedPlans:
          tripPlans.length,
        reviews:
          reviews.length,
        generatedPlans:
          generatedPlansCount,
      },

      warnings,
    });
  } catch (err) {
    console.error(
      'Admin user details error:',
      err
    );

    return res.status(500).json({
      error: 'Could not load user details.',
    });
  }
});


router.patch('/users/:id/ban', async (req, res) => {
  const db = req.supabaseAdmin;
  const profileId = String(req.params.id || '').trim();
  const duration = String(req.body?.duration || '').trim();

  const allowedDurations = new Set([
    '24h',      // One day
    '168h',     // One week
    '720h',     // About one month
    '8760h',    // One year
    '876000h',  // Very long ban
  ]);

  if (!profileId) {
    return sendBadRequest(res, 'user id is required');
  }

  if (!allowedDurations.has(duration)) {
    return sendBadRequest(res, 'invalid ban duration');
  }

  try {
    const { data: profile, error: profileError } = await db
      .from('profiles')
      .select('id,auth_uid,email,full_name,role')
      .eq('id', profileId)
      .maybeSingle();

    if (profileError) {
      return sendBadRequest(res, profileError);
    }

    if (!profile) {
      return res.status(404).json({
        error: 'user not found',
      });
    }

    if (!profile.auth_uid) {
      return sendBadRequest(
        res,
        'this profile is not linked to an authentication account'
      );
    }

    // Prevent banning administrator accounts.
    if (String(profile.role || '').toLowerCase() === 'admin') {
      return sendBadRequest(
        res,
        'admin accounts cannot be banned'
      );
    }

    const { data, error } =
      await db.auth.admin.updateUserById(
        profile.auth_uid,
        {
          ban_duration: duration,
        }
      );

    if (error) {
      return sendBadRequest(res, error);
    }

    return res.status(200).json({
      message: 'User banned successfully.',
      user: {
        id: profile.id,
        email: profile.email,
        fullName: profile.full_name,
        bannedUntil:
          data?.user?.banned_until || null,
      },
    });
  } catch (err) {
    console.error('Admin ban user error:', err);

    return res.status(500).json({
      error: 'Could not ban user.',
    });
  }
});

router.patch('/users/:id/unban', async (req, res) => {
  const db = req.supabaseAdmin;
  const profileId = String(req.params.id || '').trim();

  if (!profileId) {
    return sendBadRequest(res, 'user id is required');
  }

  try {
    const { data: profile, error: profileError } = await db
      .from('profiles')
      .select('id,auth_uid,email,full_name')
      .eq('id', profileId)
      .maybeSingle();

    if (profileError) {
      return sendBadRequest(res, profileError);
    }

    if (!profile) {
      return res.status(404).json({
        error: 'user not found',
      });
    }

    if (!profile.auth_uid) {
      return sendBadRequest(
        res,
        'this profile is not linked to an authentication account'
      );
    }

    const { data, error } =
      await db.auth.admin.updateUserById(
        profile.auth_uid,
        {
          ban_duration: 'none',
        }
      );

    if (error) {
      return sendBadRequest(res, error);
    }

    return res.status(200).json({
      message: 'User unbanned successfully.',
      user: {
        id: profile.id,
        email: profile.email,
        fullName: profile.full_name,
        bannedUntil:
          data?.user?.banned_until || null,
      },
    });
  } catch (err) {
    console.error('Admin unban user error:', err);

    return res.status(500).json({
      error: 'Could not unban user.',
    });
  }
});

router.patch('/users/:id', async (req, res) => {
  const db = req.supabaseAdmin;
  const body = req.body || {};
const allowedRoles = new Set([
  'visitor',
  'student',
  'family',
  'vendor',
  'guide',
  'admin',
]);  const payload = {};

  if (body.full_name !== undefined) payload.full_name = String(body.full_name).trim();
  if (body.role !== undefined) {
    const role = String(body.role).toLowerCase();
    if (!allowedRoles.has(role)) {
      return sendBadRequest(res, 'invalid role');
    }
    payload.role = role;
  }

  if (!Object.keys(payload).length) {
    return sendBadRequest(res, 'no valid fields to update');
  }

  try {
    const { data, error } = await db
      .from('profiles')
      .update(payload)
      .eq('id', req.params.id)
      .select('id,email,full_name,role,city,country,created_at')
      .maybeSingle();
    if (error) return sendBadRequest(res, error);
    if (!data) return res.status(404).json({ error: 'user not found' });
    return res.status(200).json({ user: data });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// ---------------------------------------------------------------------------
// Reviews moderation
// ---------------------------------------------------------------------------
router.get('/reviews', async (req, res) => {
  const db = req.supabaseAdmin;
  const destinationSlug = String(
    req.query.destination_slug || 'jericho-palestine'
  ).trim();

  try {
    const { data, error } = await db
      .from('reviews')
      .select(`
        id,
        rating,
        comment,
        photo_urls,
        created_at,
        profile_id,
        landmark_id,
        profiles (
          full_name,
          email
        ),
        landmarks!inner (
          slug,
          title_en,
          title_ar,
          destination_slug
        )
      `)
      .eq('landmarks.destination_slug', destinationSlug)
      .order('created_at', { ascending: false })
      .limit(100);

    if (error) return sendBadRequest(res, error);
    return res.status(200).json({ reviews: data || [] });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.delete('/reviews/:id', async (req, res) => {
  const db = req.supabaseAdmin;
  try {
    const { error } = await db.from('reviews').delete().eq('id', req.params.id);
    if (error) return sendBadRequest(res, error);
    return res.status(200).json({ ok: true });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// ---------------------------------------------------------------------------
// Vendor shops
// ---------------------------------------------------------------------------
router.get('/vendor-shops', async (req, res) => {
  try {
    const status = req.query.status
      ? String(req.query.status)
      : undefined;
    const destinationSlug = String(
      req.query.destination_slug || 'jericho-palestine'
    ).trim();

    const shops = await listShopsForAdmin(req.supabaseAdmin, {
      status,
      destinationSlug,
      destination_slug: destinationSlug,
    });

    return res.status(200).json({ shops });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/vendor-shops/:id', async (req, res) => {
  try {
    const shops = await listShopsForAdmin(req.supabaseAdmin);
    const shop = shops.find((s) => s.id === req.params.id);
    if (!shop) return res.status(404).json({ error: 'Shop not found' });
    const products = await listProductsForShop(req.supabaseAdmin, req.params.id);
    return res.status(200).json({ shop, products });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.patch('/vendor-shops/:id/approve', async (req, res) => {
  try {
    const result = await approveShop(
      req.supabaseAdmin,
      req.params.id
    );

    if (result.error) {
      return sendBadRequest(res, result.error);
    }

    /*
     * Notify the vendor after the shop
     * is approved successfully.
     */
    try {
      const profileId =
        result.shop?.ownerProfileId;

      if (profileId) {
        const pushResult =
          await sendPushToProfile(
            req.supabaseAdmin,
            profileId,
            {
              title: 'Shop Approved ✅',
              body:
                'Congratulations! Your vendor shop has been approved by the administration.',
              data: {
                type: 'vendor_shop_approved',
                shopId: result.shop.id,
                status: 'approved',
              },
            }
          );

        console.log(
          'Vendor shop approval push result:',
          pushResult
        );
      }
    } catch (pushError) {
      /*
       * Push failure must not cancel
       * a successful shop approval.
       */
      console.error(
        'Vendor shop approval push error:',
        pushError
      );
    }

    return res.status(200).json({
      shop: result.shop,
    });
  } catch (err) {
    return res.status(500).json({
      error: String(err),
    });
  }
});

router.patch('/vendor-shops/:id/reject', async (req, res) => {
  try {
    const reason =
      req.body?.reason ||
      req.body?.rejectionReason;

    const result = await rejectShop(
      req.supabaseAdmin,
      req.params.id,
      reason
    );

    if (result.error) {
      return sendBadRequest(res, result.error);
    }

    try {
      const profileId =
        result.shop?.ownerProfileId;

      if (profileId) {
        const rejectionReason =
          String(reason || '').trim();

        const pushResult =
          await sendPushToProfile(
            req.supabaseAdmin,
            profileId,
            {
              title:
                'Shop Application Rejected ❌',
              body: rejectionReason
                ? `Your vendor shop application was rejected. Reason: ${rejectionReason}`
                : 'Your vendor shop application was rejected by the administration.',
              data: {
                type: 'vendor_shop_rejected',
                shopId: result.shop.id,
                status: 'rejected',
              },
            }
          );

        console.log(
          'Vendor shop rejection push result:',
          pushResult
        );
      }
    } catch (pushError) {
      console.error(
        'Vendor shop rejection push error:',
        pushError
      );
    }

    return res.status(200).json({
      shop: result.shop,
    });
  } catch (err) {
    return res.status(500).json({
      error: String(err),
    });
  }
});

router.patch('/vendor-shops/:id/suspend', async (req, res) => {
  try {
    const suspended = req.body?.suspended !== false;
    const result = await suspendShop(req.supabaseAdmin, req.params.id, suspended);
    if (result.error) return sendBadRequest(res, result.error);
    return res.status(200).json({ shop: result.shop });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.put('/vendor-shops/:id', async (req, res) => {
  try {
    const result = await adminUpdateShop(req.supabaseAdmin, req.params.id, req.body || {});
    if (result.error) return sendBadRequest(res, result.error);
    return res.status(200).json({ shop: result.shop });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.delete('/vendor-shops/:id', async (req, res) => {
  try {
    await deleteShop(req.supabaseAdmin, req.params.id);
    return res.status(200).json({ ok: true });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.delete('/vendor-products/:id', async (req, res) => {
  try {
    const db = req.supabaseAdmin;
    const { data: product, error: loadErr } = await db
      .from('vendor_products')
      .select('id,shop_id')
      .eq('id', req.params.id)
      .maybeSingle();
    if (loadErr) return sendBadRequest(res, loadErr);
    if (!product) return res.status(404).json({ error: 'Product not found' });
    const result = await deleteProduct(db, product.shop_id, product.id);
    if (result.error) return res.status(404).json({ error: result.error });
    return res.status(200).json({ ok: true });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// Landmark lookup for forms
router.get('/lookup/landmarks', async (req, res) => {
  const db = req.supabaseAdmin;
  const destinationSlug = String(
    req.query.destination_slug || 'jericho-palestine'
  ).trim();

  try {
    const { data, error } = await db
      .from('landmarks')
      .select('id,slug,title_en,title_ar,destination_slug')
      .eq('is_active', true)
      .eq('destination_slug', destinationSlug)
      .order('title_en');

    if (error) return sendBadRequest(res, error);
    return res.status(200).json({ landmarks: data || [] });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

// ---------------------------------------------------------------------------
// Student quizzes
// ---------------------------------------------------------------------------
const {
  listQuizzesForAdmin,
  getQuizAdminDetail,
  upsertQuizForLandmark,
  createQuestion,
  updateQuestion,
  deleteQuestion,
} = require('../services/quizService');
const {
  generateQuizQuestions,
  saveAiGeneratedQuestions,
} = require('../services/quizAiService');

router.get('/quizzes', async (req, res) => {
  const destinationSlug = String(
    req.query.destination_slug || 'jericho-palestine'
  ).trim();

  try {
const items = await listQuizzesForAdmin(
  req.supabaseAdmin,
  {
    destinationSlug,
  }
);
    return res.status(200).json({ quizzes: items });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/quizzes/landmark/:slug', async (req, res) => {
  try {
    const result = await getQuizAdminDetail(req.supabaseAdmin, req.params.slug);
    if (result.error) return res.status(404).json({ error: result.error });
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.put('/quizzes/landmark/:slug', async (req, res) => {
  try {
    const result = await upsertQuizForLandmark(
      req.supabaseAdmin,
      req.params.slug,
      req.body || {}
    );
    if (result.error) return sendBadRequest(res, result.error);
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post('/quizzes/landmark/:slug/generate-ai', async (req, res) => {
  try {
    const questionCount = Math.min(
      Math.max(Number(req.body?.questionCount) || 5, 1),
      10
    );

    const { data: landmark, error: landmarkError } = await req.supabaseAdmin
      .from('landmarks')
      .select(
        'id,slug,title_en,title_ar,description_en,description_ar,category'
      )
      .eq('slug', req.params.slug)
      .maybeSingle();

    if (landmarkError) throw landmarkError;
    if (!landmark) {
      return res.status(404).json({ error: 'Landmark not found' });
    }

    const quizResult = await upsertQuizForLandmark(
      req.supabaseAdmin,
      req.params.slug,
      {
        titleEn: `${landmark.title_en} Quiz`,
        titleAr: `اختبار ${landmark.title_ar || landmark.title_en}`,
        isActive: true,
      }
    );

    if (quizResult.error) {
      return sendBadRequest(res, quizResult.error);
    }

    const quizId = quizResult.quiz?.id;
    if (!quizId) {
      return res.status(500).json({ error: 'Quiz ID was not found' });
    }

    const questions = await generateQuizQuestions({
      landmarkNameEn: landmark.title_en,
      landmarkNameAr: landmark.title_ar,
      descriptionEn: landmark.description_en,
      descriptionAr: landmark.description_ar,
      category: landmark.category,
      questionCount,
    });

    const savedQuestions = await saveAiGeneratedQuestions(
      req.supabaseAdmin,
      quizId,
      questions
    );

    return res.status(201).json({
      ok: true,
      generated: savedQuestions.length,
      questions: savedQuestions,
    });
  } catch (err) {
    console.error('AI quiz generation error:', err);
    return res.status(500).json({
      error: err?.message || 'Could not generate quiz questions',
    });
  }
});

router.post('/quizzes/:quizId/questions', async (req, res) => {
  try {
    const result = await createQuestion(
      req.supabaseAdmin,
      req.params.quizId,
      req.body || {}
    );
    if (result.error) return sendBadRequest(res, result.error);
    return res.status(201).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.patch('/quiz-questions/:id', async (req, res) => {
  try {
    const result = await updateQuestion(
      req.supabaseAdmin,
      req.params.id,
      req.body || {}
    );
    if (result.error) return sendBadRequest(res, result.error);
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.delete('/quiz-questions/:id', async (req, res) => {
  try {
    await deleteQuestion(req.supabaseAdmin, req.params.id);
    return res.status(200).json({ ok: true });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});


// ---------------------------------------------------------------------------
// Tour guides and guide bookings
// ---------------------------------------------------------------------------
router.get('/guides', async (req, res) => {
  const db = req.supabaseAdmin;
  const destinationSlug = String(
    req.query.destination_slug || 'jericho-palestine'
  ).trim();

  try {
    const status = req.query.status
      ? String(req.query.status).trim().toLowerCase()
      : null;

    const [{ data: profiles, error: profilesError }, guides] = await Promise.all([
      db.from('profiles')
        .select('id')
        .eq('destination_slug', destinationSlug),
        
      listGuidesForAdmin(db, status),
    ]);

    if (profilesError) return sendBadRequest(res, profilesError);

    const allowedIds = new Set((profiles || []).map((item) => String(item.id)));
    const filteredGuides = (guides || []).filter((guide) => {
      const candidateIds = [
        guide?.id,
        guide?.profile_id,
        guide?.profileId,
        guide?.user_id,
        guide?.userId,
        guide?.profile?.id,
        guide?.profiles?.id,
      ].filter(Boolean).map(String);

      return candidateIds.some((id) => allowedIds.has(id));
    });

    return res.status(200).json({ guides: filteredGuides });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});



router.get('/guides/:id/plans', async (req, res) => {
  try {
    const result = await getGuidePlansForAdmin(
      req.supabaseAdmin,
      req.params.id,
    );

    if (!result) {
      return res.status(404).json({ error: 'Guide not found.' });
    }

    return res.status(200).json(result);
  } catch (err) {
    console.error('Admin guide plans error:', err);
    const message = err?.message || err?.details || String(err);
    return res.status(500).json({ error: message });
  }
});

router.patch('/guides/:id/approve', async (req, res) => {
  try {
    const result = await approveGuide(
      req.supabaseAdmin,
      req.params.id
    );

    if (result.error) {
      return sendBadRequest(res, result.error);
    }

    try {
      const profileId =
        result.guide?.profile_id;

      if (profileId) {
        const pushResult =
          await sendPushToProfile(
            req.supabaseAdmin,
            profileId,
            {
              title:
                'Guide Application Approved ✅',
              body:
                'Congratulations! Your guide application has been approved. You can now access your guide account.',
              data: {
                type:
                  'guide_application_approved',
                guideId:
                  result.guide.id,
                status:
                  'approved',
              },
            }
          );

        console.log(
          'Guide approval push result:',
          pushResult
        );
      }
    } catch (pushError) {
      console.error(
        'Guide approval push error:',
        pushError
      );
    }

    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({
      error: String(err),
    });
  }
});

router.patch('/guides/:id/reject', async (req, res) => {
  try {
    const result = await rejectGuide(
      req.supabaseAdmin,
      req.params.id
    );

    if (result.error) {
      return sendBadRequest(res, result.error);
    }

    try {
      const profileId =
        result.guide?.profile_id;

      if (profileId) {
        const pushResult =
          await sendPushToProfile(
            req.supabaseAdmin,
            profileId,
            {
              title:
                'Guide Application Rejected ❌',
              body:
                'Your guide application was not approved. Please review your information and contact the administration if needed.',
              data: {
                type:
                  'guide_application_rejected',
                guideId:
                  result.guide.id,
                status:
                  'rejected',
              },
            }
          );

        console.log(
          'Guide rejection push result:',
          pushResult
        );
      }
    } catch (pushError) {
      console.error(
        'Guide rejection push error:',
        pushError
      );
    }

    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({
      error: String(err),
    });
  }
});

router.get('/guide-bookings', async (req, res) => {
  try {
    const bookings = await listBookingsForAdmin(req.supabaseAdmin);
    return res.status(200).json({ bookings });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.patch('/guide-bookings/:id/assign', async (req, res) => {
  try {
    const guideId = String(req.body?.guide_id || '').trim();
    if (!guideId) return sendBadRequest(res, 'guide_id is required');
    const result = await assignGuideByAdmin(req.supabaseAdmin, req.params.id, guideId);
    if (result.error) return sendBadRequest(res, result.error);
    return res.status(200).json(result);
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});
router.get('/destinations', async (req, res) => {
  try {
    const { data, error } = await req.supabaseAdmin
      .from('destinations')
      .select('*')
      .order('title_en');

    if (error) {
      return res.status(400).json({ error: error.message });
    }

    return res.status(200).json({
      destinations: data || [],
    });
  } catch (err) {
    return res.status(500).json({
      error: String(err),
    });
  }
});
router.patch('/destinations/:slug', async (req, res) => {
  const db = req.supabaseAdmin;
  const slug = String(req.params.slug || '').trim();
  const body = req.body || {};

  if (!slug) {
    return sendBadRequest(res, 'destination slug is required');
  }

  const allowed = [
    'city',
    'city_ar',
    'country',
    'country_ar',
    'title_en',
    'title_ar',
    'description_en',
    'description_ar',
    'image_url',
    'center_latitude',
    'center_longitude',
    'default_zoom',
    'is_active',
  ];

  const payload = pickBody(body, allowed);

  if (payload.center_latitude !== undefined) {
    payload.center_latitude = parseNumber(payload.center_latitude);
  }

  if (payload.center_longitude !== undefined) {
    payload.center_longitude = parseNumber(payload.center_longitude);
  }

  if (payload.default_zoom !== undefined) {
    payload.default_zoom = parseNumber(payload.default_zoom, 14);
  }

  payload.updated_at = new Date().toISOString();

  if (!Object.keys(payload).length) {
    return sendBadRequest(res, 'no valid fields to update');
  }

  try {
    const { data, error } = await db
      .from('destinations')
      .update(payload)
      .eq('slug', slug)
      .select('*')
      .maybeSingle();

    if (error) {
      return sendBadRequest(res, error);
    }

    if (!data) {
      return res.status(404).json({
        error: 'destination not found',
      });
    }

    return res.status(200).json({
      destination: data,
    });
  } catch (err) {
    return res.status(500).json({
      error: String(err),
    });
  }
});
router.post('/destinations', async (req, res) => {
  const db = req.supabaseAdmin;
  const body = req.body || {};

  const slug = String(body.slug || '').trim();
  const titleEn = String(body.title_en || '').trim();
  const titleAr = String(body.title_ar || '').trim();

  if (!slug || !titleEn || !titleAr) {
    return sendBadRequest(
      res,
      'slug, title_en, and title_ar are required',
    );
  }

  const payload = {
    slug,
    city: body.city || titleEn,
    city_ar: body.city_ar || titleAr,
    country: body.country || 'Palestine',
    country_ar: body.country_ar || 'فلسطين',
    title_en: titleEn,
    title_ar: titleAr,
    description_en: body.description_en || null,
    description_ar: body.description_ar || null,
    image_url: body.image_url || null,
    center_latitude: parseNumber(body.center_latitude, 31.8611),
    center_longitude: parseNumber(body.center_longitude, 35.4618),
    default_zoom: parseNumber(body.default_zoom, 14),
    is_active: body.is_active !== false,
    updated_at: new Date().toISOString(),
  };

  try {
    const { data, error } = await db
      .from('destinations')
      .insert(payload)
      .select('*')
      .single();

    if (error) {
      return sendBadRequest(res, error);
    }

    return res.status(201).json({
      destination: data,
    });
  } catch (err) {
    return res.status(500).json({
      error: String(err),
    });
  }
});
module.exports = router;
