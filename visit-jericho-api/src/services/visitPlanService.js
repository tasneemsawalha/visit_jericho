const {
  buildRoadRouteGeometry,
  attachItineraryTravelEstimates,
  orderByNearestNeighbor,
  haversineMeters,
} = require('./routeGeometry');
const { loadEssentialServices } = require('./essentialServicesService');
const { loadPublicVendorShops } = require('./vendorShopsService');
const { getJerichoWeather, buildPlanWeatherNote } = require('./weatherService');

const DURATION_STOP_LIMITS = {
  short: { min: 2, max: 3, label: '2-3 hours', labelAr: '2-3 ساعات' },
  half_day: { min: 3, max: 5, label: 'Half day', labelAr: 'نصف يوم' },
  full_day: { min: 5, max: 7, label: 'Full day', labelAr: 'يوم كامل' },
};

const BUDGET_TIERS = {
  low: new Set(['free', 'low']),
  medium: new Set(['free', 'low', 'medium']),
  high: new Set(['free', 'low', 'medium', 'high']),
  flexible: new Set(['free', 'low', 'medium', 'high']),
};

const BUDGET_LABELS = {
  low: { en: 'Low cost', ar: 'تكلفة منخفضة' },
  medium: { en: 'Moderate budget', ar: 'ميزانية متوسطة' },
  high: { en: 'Premium budget', ar: 'ميزانية مرتفعة' },
  flexible: { en: 'Flexible budget', ar: 'ميزانية مرنة' },
};

const PACE_LABELS = {
  relaxed: { en: 'Relaxed pace', ar: 'وتيرة هادئة' },
  easy: { en: 'Easy pace', ar: 'وتيرة مريحة' },
  moderate: { en: 'Moderate pace', ar: 'وتيرة متوسطة' },
  intensive: { en: 'Learning pace', ar: 'وتيرة تعليمية' },
};

const ROUTE_ACCENTS = {
  balanced: '#4FD1C5',
  heritage: '#38BDF8',
  scenic: '#F59E0B',
  cultural: '#A78BFA',
  family: '#34D399',
  educational: '#7DD3FC',
  adventure: '#FB7185',
  quick: '#34D399',
};

function parseInterests(value) {
  if (!value) return [];
  if (Array.isArray(value)) return value.map((v) => String(v).trim().toLowerCase()).filter(Boolean);
  return String(value)
    .split(',')
    .map((v) => v.trim().toLowerCase())
    .filter(Boolean);
}


function parseBoolean(value, fallback = false) {
  if (typeof value === 'boolean') return value;
  const normalized = String(value ?? '').trim().toLowerCase();
  if (['true', '1', 'yes', 'y'].includes(normalized)) return true;
  if (['false', '0', 'no', 'n'].includes(normalized)) return false;
  return fallback;
}

function clampInt(value, min, max, fallback) {
  const parsed = Number.parseInt(String(value ?? ''), 10);
  if (!Number.isFinite(parsed)) return fallback;
  return Math.max(min, Math.min(max, parsed));
}

function normalizeFamilyWalking(value) {
  const normalized = String(value || '').trim().toLowerCase();
  return ['low', 'easy', 'moderate'].includes(normalized)
    ? normalized
    : 'easy';
}

function normalizeKidsInterest(value) {
  const normalized = String(value || '').trim().toLowerCase();
  return ['mixed', 'nature', 'history', 'fun'].includes(normalized)
    ? normalized
    : 'mixed';
}

function buildFamilySuitability(landmark, prefs) {
  if (!prefs?.familyMode) return null;

  const effort = String(landmark.visit_effort || 'easy').toLowerCase();
  const minutes = Number(landmark.typical_duration_minutes) || 30;
  const crowd = String(landmark.expected_crowd || 'low').toLowerCase();
  const tripTypes = Array.isArray(landmark.trip_types)
    ? landmark.trip_types.map((item) => String(item).toLowerCase())
    : [];

  let score = 60;
  const reasonsEn = [];
  const reasonsAr = [];

  if (tripTypes.includes('family')) {
    score += 20;
    reasonsEn.push('Family route');
    reasonsAr.push('مسار عائلي');
  }

  if (effort === 'low' || effort === 'easy') {
    score += 12;
    reasonsEn.push('Lower effort');
    reasonsAr.push('جهد أقل');
  } else if (effort === 'hard') {
    score -= 25;
    reasonsEn.push('Higher walking effort');
    reasonsAr.push('جهد مشي أعلى');
  }

  if (minutes <= 45) {
    score += 8;
    reasonsEn.push('Shorter stop');
    reasonsAr.push('محطة أقصر');
  } else if (minutes >= 90) {
    score -= 10;
  }

  if (crowd === 'high') {
    score -= 8;
  }

  if (prefs.hasStroller && (effort === 'medium' || effort === 'hard')) {
    score -= 18;
  }

  score = Math.max(0, Math.min(100, score));

  let label = 'Good family fit';
  let labelAr = 'مناسب للعائلة';
  if (score >= 82) {
    label = 'Excellent family fit';
    labelAr = 'ممتاز للعائلة';
  } else if (score < 55) {
    label = 'Consider with care';
    labelAr = 'يحتاج بعض الانتباه';
  }

  return {
    score,
    label,
    labelAr,
    effort,
    expectedMinutes: minutes,
    reasonsEn: reasonsEn.slice(0, 3),
    reasonsAr: reasonsAr.slice(0, 3),
  };
}


function seededRandom(seed) {
  let state = 0;
  for (let i = 0; i < seed.length; i++) {
    state = (state + seed.charCodeAt(i) * (i + 1)) % 2147483647;
  }
  return () => {
    state = (state * 16807) % 2147483647;
    return (state - 1) / 2147483646;
  };
}

function shuffleWithSeed(items, seed, swapCount = 3) {
  if (items.length < 3) return [...items];
  const rand = seededRandom(seed);
  const result = [...items];
  for (let i = 0; i < swapCount; i++) {
    const a = Math.floor(rand() * result.length);
    const b = Math.floor(rand() * result.length);
    [result[a], result[b]] = [result[b], result[a]];
  }
  return result;
}

function formatCost(min, max, currency = '$') {
  const lo = Number(min) || 0;
  const hi = Number(max) || 0;
  if (lo === 0 && hi === 0) return 'Free';
  if (lo === hi) return `${currency}${lo}`;
  return `${currency}${lo}-${hi}`;
}

function formatDuration(minutes) {
  const m = Math.max(1, Number(minutes) || 30);
  if (m < 60) return `${m} min`;
  const h = Math.floor(m / 60);
  const rem = m % 60;
  return rem ? `${h}h ${rem}m` : `${h}h`;
}

function normalizeCity(value) {
  return String(value || '').trim().toLowerCase();
}

function matchesLocation(landmark, city, country) {
  const lmCity = normalizeCity(landmark.city);
  const lmCountry = normalizeCity(landmark.country);
  const targetCity = normalizeCity(city);
  const targetCountry = normalizeCity(country);

  if (targetCity && lmCity && lmCity !== targetCity) return false;
  if (targetCountry && lmCountry && lmCountry !== targetCountry) return false;
  return true;
}

function scoreLandmark(landmark, prefs, recentSlugs) {
  let score = Number(landmark.priority_score) || 50;
  const interestWeights = landmark.interest_weights || {};

  for (const interest of prefs.interests) {
    if (interestWeights[interest]) {
      score += interestWeights[interest] * 4;
    }
  }

  if (prefs.tripType !== 'balanced' && Array.isArray(landmark.trip_types)) {
    if (landmark.trip_types.includes(prefs.tripType)) score += 18;
    if (landmark.trip_types.includes('quick') && prefs.duration === 'short') score += 10;
  }

  const allowedBudget = BUDGET_TIERS[prefs.budget] || BUDGET_TIERS.flexible;
  if (!allowedBudget.has(landmark.budget_tier)) score -= 25;

  if (prefs.role === 'student' && Array.isArray(landmark.trip_types)) {
    if (landmark.trip_types.includes('educational')) score += 12;
    if (landmark.trip_types.includes('heritage')) score += 8;
  }

  if (prefs.role === 'family' && Array.isArray(landmark.trip_types)) {
    if (landmark.trip_types.includes('family')) score += 15;
  }

  if (prefs.familyMode) {
    const effort = String(landmark.visit_effort || 'easy').toLowerCase();
    const minutes = Number(landmark.typical_duration_minutes) || 30;
    const crowd = String(landmark.expected_crowd || 'low').toLowerCase();
    const tripTypes = Array.isArray(landmark.trip_types)
      ? landmark.trip_types.map((item) => String(item).toLowerCase())
      : [];

    if (tripTypes.includes('family')) score += 18;

    if (prefs.walkingTolerance === 'low') {
      if (effort === 'low') score += 20;
      else if (effort === 'easy') score += 12;
      else if (effort === 'medium') score -= 18;
      else if (effort === 'hard') score -= 35;
    } else if (prefs.walkingTolerance === 'easy') {
      if (effort === 'low' || effort === 'easy') score += 12;
      else if (effort === 'medium') score -= 8;
      else if (effort === 'hard') score -= 25;
    } else if (effort === 'hard') {
      score -= 10;
    }

    if (prefs.hasStroller) {
      if (effort === 'low') score += 12;
      else if (effort === 'easy') score += 6;
      else if (effort === 'medium') score -= 14;
      else if (effort === 'hard') score -= 30;
    }

    if (prefs.children > 0 && prefs.youngestAge <= 5) {
      if (minutes <= 45) score += 12;
      if (minutes >= 90) score -= 16;
      if (crowd === 'high') score -= 10;
    }

    if (prefs.restBreaks) {
      if (minutes <= 60) score += 7;
      if (minutes > 90) score -= 8;
    }

    if (prefs.kidsInterest === 'nature' && tripTypes.includes('scenic')) {
      score += 12;
    }
    if (
      prefs.kidsInterest === 'history' &&
      (tripTypes.includes('heritage') || tripTypes.includes('cultural'))
    ) {
      score += 12;
    }
    if (
      prefs.kidsInterest === 'fun' &&
      (tripTypes.includes('family') || tripTypes.includes('quick'))
    ) {
      score += 12;
    }
  }

  if (recentSlugs.includes(landmark.slug)) score -= 30;

  return score;
}

function buildLandmarkView(landmark, accent, prefs = null) {
  return {
    id: landmark.id,
    slug: landmark.slug,
    title: landmark.title_en,
    titleAr: landmark.title_ar || '',
    subtitle: landmark.description_en || '',
    label: landmark.label_en || landmark.category || '',
    labelAr: landmark.label_ar || '',
    lat: landmark.latitude,
    lng: landmark.longitude,
    accent,
    audioEn: landmark.audio_en_url || null,
    audioAr: landmark.audio_ar_url || null,
    bestVisitTime: landmark.best_visit_time || null,
    expectedVisitDurationMinutes: landmark.typical_duration_minutes || 30,
    expectedCrowd: landmark.expected_crowd || 'low',
    imageUrl: landmark.image_url || null,
    budgetTier: landmark.budget_tier,
    entryCost: formatCost(landmark.entry_cost_min, landmark.entry_cost_max),
    visitEffort: landmark.visit_effort || 'easy',
    familySuitability: buildFamilySuitability(landmark, prefs),
  };
}

function buildItineraryFromLandmarks(
  orderedLandmarks,
  activitiesByLandmark,
  startHour = 9,
  prefs = {}
) {
  const itinerary = [];
  let cursorMinutes = startHour * 60;

  for (let index = 0; index < orderedLandmarks.length; index += 1) {
    const landmark = orderedLandmarks[index];
    const activities = activitiesByLandmark[landmark.id] || [];
    const activity = activities[0];
    const visitMinutes =
      activity?.duration_minutes ||
      landmark.typical_duration_minutes ||
      30;

    const hours = Math.floor(cursorMinutes / 60);
    const mins = cursorMinutes % 60;
    const time =
      `${String(hours).padStart(2, '0')}:` +
      `${String(mins).padStart(2, '0')}`;

    const hasNextStop = index < orderedLandmarks.length - 1;

    let breakAfterMinutes = 0;
    let breakTitle = '';
    let breakTitleAr = '';

    if (
      prefs.familyMode &&
      prefs.restBreaks &&
      hasNextStop
    ) {
      const visitEndMinutes = cursorMinutes + visitMinutes;

      const nearLunch =
        visitEndMinutes >= 11 * 60 + 30 &&
        visitEndMinutes <= 13 * 60 + 30;

      const veryYoungChild =
        Number(prefs.children || 0) > 0 &&
        Number(prefs.youngestAge || 18) <= 5;

      const shouldAddBreak =
        nearLunch ||
        veryYoungChild ||
        index % 2 === 1;

      if (shouldAddBreak) {
        breakAfterMinutes = nearLunch ? 35 : 20;
        breakTitle = nearLunch
          ? 'Family lunch & rest'
          : 'Family comfort break';
        breakTitleAr = nearLunch
          ? 'استراحة وغداء عائلي'
          : 'استراحة عائلية مريحة';
      }
    }

    itinerary.push({
      time,
      title: activity?.title_en || landmark.title_en,
      titleAr: activity?.title_ar || landmark.title_ar || '',
      subtitle: activity?.description_en || landmark.description_en || '',
      subtitleAr: activity?.description_ar || landmark.description_ar || '',
      cost: activity
        ? formatCost(activity.cost_min, activity.cost_max)
        : formatCost(
            landmark.entry_cost_min,
            landmark.entry_cost_max
          ),
      effort: activity?.effort || landmark.visit_effort || 'easy',
      duration: formatDuration(visitMinutes),
      durationMinutes: visitMinutes,
      breakAfterMinutes,
      breakTitle,
      breakTitleAr,
      lat: landmark.latitude,
      lng: landmark.longitude,
      landmarkSlug: landmark.slug,
      activitySlug: activity?.slug || null,
      landmarkId: landmark.id,
    });

    cursorMinutes +=
      visitMinutes +
      15 +
      breakAfterMinutes;
  }

  return itinerary;
}

function buildExperiences(activities, role, limit = 3) {
  return activities
    .filter((a) => {
      const roles = a.target_roles || [];
      return roles.length === 0 || roles.includes(role) || roles.includes('all');
    })
    .slice(0, limit)
    .map((a) => ({
      title: a.title_en,
      titleAr: a.title_ar || '',
      subtitle: a.description_en || '',
      subtitleAr: a.description_ar || '',
      label: formatDuration(a.duration_minutes),
      icon: a.icon || 'place',
      cost: formatCost(a.cost_min, a.cost_max),
      landmarkSlug: a.landmark_slug || null,
    }));
}

function inferRouteTripType(template) {
  if (template.trip_type) return template.trip_type;
  const id = String(template.id || '');
  if (id.includes('scenic')) return 'scenic';
  if (id.includes('short') || id.includes('quick')) return 'quick';
  if (id.includes('heritage')) return 'heritage';
  if (id.includes('family')) return 'family';
  if (id.includes('transit')) return 'quick';
  return 'balanced';
}

function buildStableSeed(userId, prefs, userPrefsUpdatedAt) {
  const key = [
    userId || 'anon',
    userPrefsUpdatedAt || 'default',
    prefs.duration,
    prefs.budget,
    prefs.tripType,
    prefs.pace,
    ...(prefs.interests || []).slice().sort(),
  ].join('|');
  let hash = 0;
  for (let i = 0; i < key.length; i++) {
    hash = (hash << 5) - hash + key.charCodeAt(i);
    hash |= 0;
  }
  return `ps-${Math.abs(hash)}`;
}

function scoreRouteTemplate(template, prefs) {
  const tripType = inferRouteTripType(template);
  let score = 0;

  if (tripType === prefs.tripType) score += 120;
  else if (prefs.tripType === 'balanced') score += 25;
  else if (tripType === 'quick' && prefs.duration === 'short') score += 70;
  else if (tripType === 'scenic' && ['scenic', 'cultural', 'adventure'].includes(prefs.tripType)) {
    score += 45;
  } else if (tripType === 'balanced' && ['heritage', 'cultural', 'educational'].includes(prefs.tripType)) {
    score += 35;
  }

  if (template.preferred_duration === prefs.duration) score += 50;
  else if (prefs.duration === 'short' && tripType === 'quick') score += 40;
  else if (prefs.duration === 'full_day' && (template.max_stops || 0) >= 4) score += 25;

  if (template.preferred_budget === prefs.budget) score += 20;

  if (template.target_role === prefs.role) score += 150;
  else if (template.target_role && template.target_role !== 'all') score -= 40;

  for (const interest of prefs.interests) {
    const links = template.app_route_landmarks || [];
    for (const link of links) {
      const weights = {};
      for (const row of link.landmarks?.landmark_interests || []) {
        weights[row.interest_slug] = row.weight;
      }
      if (weights[interest]) score += weights[interest] * 2;
    }
  }

  return score;
}

function ensureTripTypeRoute(routeTemplates, prefs) {
  const hasExactMatch = routeTemplates.some(
    (template) => inferRouteTripType(template) === prefs.tripType
  );
  if (prefs.tripType === 'balanced' || hasExactMatch) return routeTemplates;

  const role = prefs.role || 'visitor';
  const limits = DURATION_STOP_LIMITS[prefs.duration] || DURATION_STOP_LIMITS.half_day;
  const dynamicRoute = {
    id: `${role}_${prefs.tripType}_personalized`,
    target_role: role,
    title_en: `${capitalize(prefs.tripType)} Route`,
    title_ar:
      prefs.tripType === 'heritage'
        ? 'مسار التراث'
        : prefs.tripType === 'cultural'
          ? 'مسار ثقافي'
          : prefs.tripType === 'family'
            ? 'مسار عائلي'
            : prefs.tripType === 'adventure'
              ? 'مسار مغامرة'
              : `مسار ${prefs.tripType}`,
    summary_en: `Personalized ${prefs.tripType} route based on your preferences.`,
    summary_ar: `مسار ${prefs.tripType} مخصص حسب تفضيلاتك.`,
    route_kind: `${prefs.tripType}-route`,
    trip_type: prefs.tripType,
    accent_color: ROUTE_ACCENTS[prefs.tripType] || '#4FD1C5',
    min_stops: limits.min,
    max_stops: limits.max,
    preferred_duration: prefs.duration,
    preferred_budget: prefs.budget,
    app_route_landmarks: [],
  };

  return [dynamicRoute, ...routeTemplates];
}

function tripTypeLabels(tripType) {
  const labels = {
    balanced: { en: 'Balanced Discovery', ar: 'اكتشاف متوازن' },
    heritage: { en: 'Heritage Discovery', ar: 'اكتشاف تراثي' },
    scenic: { en: 'Scenic Discovery', ar: 'اكتشاف سياحي' },
    cultural: { en: 'Cultural Discovery', ar: 'اكتشاف ثقافي' },
    educational: { en: 'Learning Discovery', ar: 'اكتشاف تعليمي' },
    family: { en: 'Family Discovery', ar: 'اكتشاف عائلي' },
    quick: { en: 'Quick Discovery', ar: 'اكتشاف سريع' },
    adventure: { en: 'Adventure Discovery', ar: 'اكتشاف مغامرة' },
  };
  return labels[tripType] || { en: 'Custom Discovery', ar: 'اكتشاف مخصص' };
}

function buildComposedVariantRoutes(prefs, scoredLandmarks) {
  const role = prefs.role || 'visitor';
  const limits = DURATION_STOP_LIMITS[prefs.duration] || DURATION_STOP_LIMITS.half_day;
  const tripTypePool =
    role === 'student'
      ? ['educational', 'heritage', 'cultural', 'scenic']
      : role === 'family'
        ? ['family', 'cultural', 'scenic', 'quick']
        : ['balanced', 'heritage', 'scenic', 'cultural'];

  const picked = shuffleWithSeed(tripTypePool, `${prefs.varietySeed}-compose`, 3).slice(0, 3);

  return picked.map((tripType, index) => {
    const labels = tripTypeLabels(tripType);
    return {
      id: `${role}_discover_${index + 1}`,
      title_en: labels.en,
      title_ar: labels.ar,
      summary_en: `Dynamically composed ${tripType} route — landmarks vary with your preferences.`,
      summary_ar: `مسار ${tripType} مُنشأ ديناميكيًا — المعالم تتغير حسب تفضيلاتك.`,
      route_kind: `${tripType}-route`,
      trip_type: tripType,
      target_role: role,
      accent_color: ROUTE_ACCENTS[tripType] || '#4FD1C5',
      min_stops: limits.min,
      max_stops: limits.max,
      preferred_duration: prefs.duration,
      preferred_budget: prefs.budget,
      app_route_landmarks: [],
      _composed: true,
    };
  });
}

function routeLandmarkSignature(route) {
  return (route.landmarks || [])
    .map((lm) => lm.slug)
    .filter(Boolean)
    .sort()
    .join('|');
}

function dedupeRouteOptions(routeOptions) {
  const seen = new Set();
  const result = [];
  for (const route of routeOptions) {
    const sig = routeLandmarkSignature(route);
    if (!sig || seen.has(sig)) continue;
    seen.add(sig);
    result.push(route);
  }
  return result;
}

function personalizeTemplateLandmarks(templateLinks, templateMeta, allLandmarks, prefs) {
  const routeTripType = templateMeta.trip_type || prefs.tripType;
  const scoredPool = allLandmarks
    .map((lm) => ({ ...lm, _score: scoreLandmark(lm, prefs, []) }))
    .sort((a, b) => b._score - a._score);
  const usedSlugs = new Set();

  const result = templateLinks.map((lm) => {
    const meta = templateMeta.app_route_landmarks.find((l) => l.landmarks?.slug === lm.slug);
    const enriched = {
      ...lm,
      best_visit_time: meta?.best_visit_time,
      expected_crowd: meta?.expected_crowd || 'low',
      typical_duration_minutes: meta?.expected_duration_minutes || lm.typical_duration_minutes,
    };

    const currentScore = scoreLandmark(lm, prefs, []);
    const alternate = scoredPool.find((candidate) => {
      if (usedSlugs.has(candidate.slug)) return false;
      if (routeTripType !== 'balanced' && Array.isArray(candidate.trip_types)) {
        if (!candidate.trip_types.includes(routeTripType) && !candidate.trip_types.includes(prefs.tripType)) {
          return false;
        }
      }
      return candidate.slug !== lm.slug && candidate._score > currentScore + 6;
    });

    usedSlugs.add((alternate || enriched).slug);
    return alternate
      ? {
          ...alternate,
          best_visit_time: enriched.best_visit_time,
          expected_crowd: enriched.expected_crowd,
          typical_duration_minutes:
            alternate.typical_duration_minutes || enriched.typical_duration_minutes,
        }
      : enriched;
  });

  const rand = seededRandom(`${prefs.varietySeed}-${templateMeta.id}-swap`);
  if (rand() > 0.35 && result.length >= 2) {
    const replaceIdx = Math.floor(rand() * result.length);
    const usedSlugs = new Set(result.map((lm) => lm.slug));
    const current = result[replaceIdx];
    const currentScore = scoreLandmark(current, prefs, []);
    const alternate = scoredPool.find(
      (candidate) =>
        !usedSlugs.has(candidate.slug) &&
        candidate.slug !== current.slug &&
        candidate._score > currentScore + 4
    );
    if (alternate) {
      result[replaceIdx] = {
        ...alternate,
        best_visit_time: current.best_visit_time,
        expected_crowd: current.expected_crowd,
        typical_duration_minutes:
          alternate.typical_duration_minutes || current.typical_duration_minutes,
      };
    }
  }

  return shuffleWithSeed(result, `${prefs.varietySeed}-${templateMeta.id}-order`, 2);
}

function trimLandmarksToDuration(landmarks, prefs) {
  const limits = DURATION_STOP_LIMITS[prefs.duration] || DURATION_STOP_LIMITS.half_day;
  if (landmarks.length <= limits.max) return landmarks;
  return landmarks.slice(0, limits.max);
}

function pickDefaultRouteId(routeOptions, prefs) {
  if (!routeOptions.length) return null;
  let best = routeOptions[0];
  let bestScore = -1;

  for (const route of routeOptions) {
    let score = 0;
    if (route.tripType === prefs.tripType) score += 120;
    if (prefs.duration === 'short' && route.tripType === 'quick') score += 60;
    if (prefs.duration === 'full_day' && (route.landmarks?.length || 0) >= 4) score += 30;
    if (route.id.includes('personalized')) score += 80;
    if (route.dbId && String(route.dbId).startsWith(`${prefs.role}_`)) score += 100;
    if (String(route.id || '').includes('discover')) score += 15;
    const seedBias =
      Math.abs(
        [...(prefs.varietySeed || '')].reduce((sum, ch) => sum + ch.charCodeAt(0), 0)
      ) % Math.max(routeOptions.length, 1);
    if (routeOptions.indexOf(route) === seedBias) score += 25;
    if (score > bestScore) {
      bestScore = score;
      best = route;
    }
  }

  return best.id;
}

function selectLandmarksForRoute(routeTemplate, scoredLandmarks, prefs, varietySeed) {
  const tripType = routeTemplate.trip_type || prefs.tripType;
  const minStops = routeTemplate.min_stops || DURATION_STOP_LIMITS[prefs.duration]?.min || 3;
  const maxStops = routeTemplate.max_stops || DURATION_STOP_LIMITS[prefs.duration]?.max || 5;

  let pool = scoredLandmarks.filter((lm) => {
    if (tripType === 'balanced') return true;
    return Array.isArray(lm.trip_types) && lm.trip_types.includes(tripType);
  });

  if (pool.length < minStops) {
    pool = [...scoredLandmarks];
  }

  pool = shuffleWithSeed(pool, `${varietySeed}-${routeTemplate.id}`, 4);
  pool.sort((a, b) => b._score - a._score);

  const selected = [];
  const usedSlugs = new Set();

  for (const lm of pool) {
    if (selected.length >= maxStops) break;
    if (usedSlugs.has(lm.slug)) continue;
    selected.push(lm);
    usedSlugs.add(lm.slug);
  }

  if (selected.length < minStops) {
    for (const lm of scoredLandmarks) {
      if (selected.length >= minStops) break;
      if (!usedSlugs.has(lm.slug)) {
        selected.push(lm);
        usedSlugs.add(lm.slug);
      }
    }
  }

  return selected;
}

async function loadPlanningData(supabaseAdmin, prefs) {
  const city = prefs.city || 'the selected city';
  const country = prefs.country || 'Palestine';
  const destinationSlug = prefs.destinationSlug || 'jericho-palestine';

  const [destRes, landmarksRes, activitiesRes, routesRes, prefsRes, logRes] = await Promise.all([
    supabaseAdmin
      .from('destinations')
      .select('*')
      .eq('is_active', true)
      .eq('slug', destinationSlug)
      .maybeSingle(),
    supabaseAdmin
      .from('landmarks')
      .select(`
        *,
        landmark_interests ( interest_slug, weight )
      `)
      .eq('is_active', true)
      .eq('destination_slug', destinationSlug),
    supabaseAdmin
      .from('activities')
      .select(`
        *,
        landmarks ( slug )
      `)
      .eq('is_active', true)
      .eq('destination_slug', destinationSlug)
      .order('priority_score', { ascending: false }),
    supabaseAdmin
      .from('app_routes')
      .select(`
        *,
        app_route_landmarks (
          position,
          best_visit_time,
          expected_duration_minutes,
          expected_crowd,
          landmarks (
            id, slug, title_en, title_ar, description_en, description_ar,
            latitude, longitude, image_url, category, trip_types, budget_tier,
            entry_cost_min, entry_cost_max, visit_effort, typical_duration_minutes,
            priority_score, audio_en_url, audio_ar_url, label_en, label_ar, city, country
          )
        )
      `)
      .eq('is_active', true)
      .eq('destination_slug', destinationSlug)
      .or(`target_role.eq.${prefs.role},target_role.eq.all`),
    prefs.profileId
      ? supabaseAdmin
          .from('user_plan_preferences')
          .select('*')
          .eq('profile_id', prefs.profileId)
          .maybeSingle()
      : Promise.resolve({ data: null, error: null }),
    prefs.profileId
      ? supabaseAdmin
          .from('plan_generation_log')
          .select('selected_landmark_slugs')
          .eq('profile_id', prefs.profileId)
          .order('generated_at', { ascending: false })
          .limit(3)
      : Promise.resolve({ data: [], error: null }),
  ]);

  const destination = destRes.data || null;

  let landmarks = (landmarksRes.data || [])
    .map((lm) => {
      const interest_weights = {};
      for (const row of lm.landmark_interests || []) {
        interest_weights[row.interest_slug] = row.weight;
      }
      return { ...lm, interest_weights };
    });


  const activities = (activitiesRes.data || []).map((a) => ({
    ...a,
    landmark_slug: a.landmarks?.slug || null,
  }));

  const routes = routesRes.data || [];
  const userPrefs = prefsRes.data;
  const recentSlugs = (logRes.data || []).flatMap((row) => row.selected_landmark_slugs || []);

  return { destination, landmarks, activities, routes, userPrefs, recentSlugs };
}

function defaultTripTypeForRole(role) {
  switch (role) {
    case 'student':
      return 'educational';
    case 'family':
      return 'family';
    default:
      return 'balanced';
  }
}

function defaultPaceForRole(role) {
  switch (role) {
    case 'student':
      return 'moderate';
    case 'family':
      return 'easy';
    default:
      return 'easy';
  }
}

function mergePreferences(queryPrefs, profile, userPrefs) {
  const role = String(profile?.role || 'visitor').toLowerCase();
  // Trip content is anchored to the destination stored on the user's profile.
  // Role = which route pool & scoring model. Preferences = saved user choices (duration, budget, etc.).
  return {
    role,
    destinationSlug: profile?.destination_slug || 'jericho-palestine',
    city: queryPrefs.city || profile?.city || 'the selected city',
    country: queryPrefs.country || 'Palestine',
    userOriginCity: profile?.city || null,
    userOriginCountry: profile?.country || null,
    duration: queryPrefs.duration || userPrefs?.preferred_duration || 'half_day',
    budget: queryPrefs.budget || userPrefs?.preferred_budget || 'medium',
    tripType:
      queryPrefs.tripType ||
      userPrefs?.preferred_trip_type ||
      defaultTripTypeForRole(role),
    pace:
      queryPrefs.pace ||
      userPrefs?.preferred_pace ||
      defaultPaceForRole(role),
    interests: queryPrefs.interests.length
      ? queryPrefs.interests
      : (userPrefs?.interest_slugs || []),
    routeId: queryPrefs.routeId || null,
    varietySeed: queryPrefs.varietySeed,
    profileId: profile?.id || null,
    familyMode: role === 'family' && queryPrefs.familyMode === true,
    adults: queryPrefs.adults,
    children: queryPrefs.children,
    youngestAge: queryPrefs.youngestAge,
    hasStroller: queryPrefs.hasStroller,
    walkingTolerance: queryPrefs.walkingTolerance,
    restBreaks: queryPrefs.restBreaks,
    kidsInterest: queryPrefs.kidsInterest,
  };
}

async function buildRouteOption(routeTemplate, landmarks, activities, destination, prefs) {
  const tripType = inferRouteTripType(routeTemplate);
  const accent = ROUTE_ACCENTS[tripType] || routeTemplate.accent_color || '#4FD1C5';

  let selectedLandmarks;

  const templateLinks = (routeTemplate.app_route_landmarks || [])
    .sort((a, b) => a.position - b.position)
    .map((link) => link.landmarks)
    .filter(Boolean);

  if (templateLinks.length >= (routeTemplate.min_stops || 2)) {
    selectedLandmarks = personalizeTemplateLandmarks(
      templateLinks,
      routeTemplate,
      landmarks,
      prefs
    );
  } else {
    const scored = landmarks
      .map((lm) => ({ ...lm, _score: scoreLandmark(lm, prefs, []) }))
      .sort((a, b) => b._score - a._score);

    selectedLandmarks = selectLandmarksForRoute(routeTemplate, scored, prefs, prefs.varietySeed);
  }

  selectedLandmarks = trimLandmarksToDuration(selectedLandmarks, prefs);

  if (!selectedLandmarks.length) return null;

  const center = destination
    ? { lat: destination.center_latitude, lng: destination.center_longitude }
    : {
        lat: selectedLandmarks[0].latitude,
        lng: selectedLandmarks[0].longitude,
      };

  const ordered = orderByNearestNeighbor(selectedLandmarks, center);
  const waypoints = ordered.map((lm) => ({ lat: lm.latitude, lng: lm.longitude }));

  const geom = await buildRoadRouteGeometry(waypoints);
  const landmarkViews = ordered.map((lm) => buildLandmarkView(lm, accent, prefs));

  const activitiesByLandmark = {};
  for (const act of activities) {
    if (!act.landmark_id) continue;
    if (!activitiesByLandmark[act.landmark_id]) activitiesByLandmark[act.landmark_id] = [];
    activitiesByLandmark[act.landmark_id].push(act);
  }

  const itinerary = buildItineraryFromLandmarks(
    ordered,
    activitiesByLandmark,
    prefs.role === 'student'
      ? 8
      : prefs.familyMode
        ? 8
        : 9,
    prefs
  );

const routeLandmarkSlugs = new Set(
  landmarkViews
    .map((landmark) => landmark.slug)
    .filter(Boolean)
);

const routeExperiences = buildExperiences(
  activities.filter((activity) =>
    routeLandmarkSlugs.has(activity.landmark_slug)
  ),
  prefs.role,
  6
);

  const totalMinutes = itinerary.reduce(
    (sum, item) =>
      sum +
      (item.durationMinutes || 30) +
      (item.breakAfterMinutes || 0),
    0
  );
  const totalCostMin = ordered.reduce((sum, lm) => sum + (Number(lm.entry_cost_min) || 0), 0);
  const totalCostMax = ordered.reduce((sum, lm) => sum + (Number(lm.entry_cost_max) || 0), 0);

  const shortId = routeTemplate.id.replace(/^(visitor|student|family)_/, '');

  return {
    id: shortId,
    dbId: routeTemplate.id,
    title: routeTemplate.title_en,
    titleAr: routeTemplate.title_ar,
    summary: routeTemplate.summary_en,
    summaryAr: routeTemplate.summary_ar,
    routeKind: routeTemplate.route_kind,
    tripType,
    accent,
    points: geom.points,
    distance: geom.distance,
    duration: geom.duration,
    landmarks: landmarkViews,
itinerary,
experiences: routeExperiences,
durationLabel: formatDuration(totalMinutes),
    budgetLabel: formatCost(totalCostMin, totalCostMax),
    paceLabel: PACE_LABELS[prefs.pace]?.en || 'Easy pace',
    durationLabelAr: formatDuration(totalMinutes),
    budgetLabelAr: formatCost(totalCostMin, totalCostMax),
    paceLabelAr: PACE_LABELS[prefs.pace]?.ar || 'وتيرة مريحة',
    totalVisitMinutes: totalMinutes,
  };
}

async function logPlanGeneration(supabaseAdmin, profileId, prefs, routeId, landmarkSlugs) {
  if (!supabaseAdmin || !profileId) return;
  try {
    await supabaseAdmin.from('plan_generation_log').insert({
      profile_id: profileId,
      variety_seed: prefs.varietySeed,
      selected_route_id: routeId,
      selected_landmark_slugs: landmarkSlugs,
      preferences: {
        duration: prefs.duration,
        budget: prefs.budget,
        tripType: prefs.tripType,
        interests: prefs.interests,
        city: prefs.city,
        country: prefs.country,
        destinationSlug: prefs.destinationSlug,
        familyMode: prefs.familyMode || false,
        familyProfile: prefs.familyMode
          ? {
              adults: prefs.adults,
              children: prefs.children,
              youngestAge: prefs.youngestAge,
              hasStroller: prefs.hasStroller,
              walkingTolerance: prefs.walkingTolerance,
              restBreaks: prefs.restBreaks,
              kidsInterest: prefs.kidsInterest,
            }
          : null,
      },
    });
  } catch (err) {
    console.warn('Plan log warning:', err.message || err);
  }
}

async function buildVisitPlan(supabaseAdmin, userData, profile, query = {}) {
  const fullName = profile?.full_name || userData?.email || 'Visitor';

  const queryPrefs = {
    city: query.city,
    country: query.country,
    duration: query.duration,
    budget: query.budget,
    tripType: query.tripType || query.trip_type,
    pace: query.pace,
    interests: parseInterests(query.interests),
    routeId: query.routeId || query.route_id,
    varietySeed: query.seed || null,
    familyMode: parseBoolean(query.familyMode || query.family_mode, false),
    adults: clampInt(query.adults, 1, 8, 2),
    children: clampInt(query.children, 0, 8, 0),
    youngestAge: clampInt(query.youngestAge || query.youngest_age, 0, 18, 18),
    hasStroller: parseBoolean(query.stroller || query.hasStroller, false),
    walkingTolerance: normalizeFamilyWalking(
      query.walkingTolerance || query.walking_tolerance
    ),
    restBreaks: parseBoolean(query.restBreaks || query.rest_breaks, false),
    kidsInterest: normalizeKidsInterest(
      query.kidsInterest || query.kids_interest
    ),
  };

  if (!supabaseAdmin) {
    return emptyPlanResponse(fullName, profile, userData, 'Database service unavailable');
  }

  let userPrefs = null;
  if (profile?.id) {
    const { data } = await supabaseAdmin
      .from('user_plan_preferences')
      .select('*')
      .eq('profile_id', profile.id)
      .maybeSingle();
    userPrefs = data;
  }

  const prefs = mergePreferences(queryPrefs, profile, userPrefs);
  prefs.varietySeed =
    queryPrefs.varietySeed ||
    buildStableSeed(userData?.id, prefs, userPrefs?.updated_at);
  const { destination, landmarks, activities, routes, recentSlugs } = await loadPlanningData(
    supabaseAdmin,
    prefs
  );


if (destination) {
  prefs.city = String(
    destination.title_en ||
    destination.city ||
    prefs.city ||
    'the selected city'
  ).trim();

  prefs.cityAr = String(
    destination.title_ar ||
    destination.city_ar ||
    destination.title_en ||
    destination.city ||
    prefs.city
  ).trim();

  prefs.country = String(
    destination.country ||
    prefs.country ||
    'Palestine'
  ).trim();
}


  if (!landmarks.length) {
    return emptyPlanResponse(
      fullName,
      profile,
      userData,
      `No landmarks found for ${prefs.city} yet. Add landmarks for this destination to the database.`
    );
  }

  const scoredLandmarks = landmarks
    .map((lm) => ({ ...lm, _score: scoreLandmark(lm, prefs, recentSlugs) }))
    .sort((a, b) => b._score - a._score);

  let routeTemplates = routes;
  if (!routeTemplates.length) {
    routeTemplates = buildDynamicRouteTemplates(prefs);
  }

  routeTemplates = ensureTripTypeRoute(routeTemplates, prefs);
  const composed = buildComposedVariantRoutes(prefs, scoredLandmarks);
  routeTemplates = [...routeTemplates, ...composed];
  routeTemplates = [...routeTemplates].sort(
    (a, b) => scoreRouteTemplate(b, prefs) - scoreRouteTemplate(a, prefs)
  );

  const routeOptions = [];
  for (const template of routeTemplates) {
    const option = await buildRouteOption(
      template,
      scoredLandmarks,
      activities,
      destination,
      prefs
    );
    if (option) routeOptions.push(option);
  }

  const uniqueRouteOptions = dedupeRouteOptions(routeOptions);

  if (!uniqueRouteOptions.length) {
    return emptyPlanResponse(fullName, profile, userData, 'Unable to compose routes from available landmarks.');
  }

  const selectedRouteId =
    queryPrefs.routeId && uniqueRouteOptions.find((r) => r.id === queryPrefs.routeId)
      ? queryPrefs.routeId
      : pickDefaultRouteId(uniqueRouteOptions, prefs);

  const selectedRoute =
    uniqueRouteOptions.find((r) => r.id === selectedRouteId) || uniqueRouteOptions[0];

  const essentialServices = await loadEssentialServices(supabaseAdmin, prefs.destinationSlug);
  const vendorShops = await loadPublicVendorShops(supabaseAdmin, prefs.destinationSlug);

  const center = destination
    ? { lat: destination.center_latitude, lng: destination.center_longitude }
    : {
        lat: selectedRoute.landmarks[0]?.lat || 31.868,
        lng: selectedRoute.landmarks[0]?.lng || 35.45,
      };

  const enrichedItinerary = attachItineraryTravelEstimates(selectedRoute.itinerary);
 const routeExperiences = selectedRoute.experiences || [];

  const durationMeta = DURATION_STOP_LIMITS[prefs.duration] || DURATION_STOP_LIMITS.half_day;
  const budgetMeta = BUDGET_LABELS[prefs.budget] || BUDGET_LABELS.flexible;
  const paceMeta = PACE_LABELS[prefs.pace] || PACE_LABELS.easy;

  await logPlanGeneration(
    supabaseAdmin,
    profile?.id,
    prefs,
    selectedRoute.dbId || selectedRoute.id,
    selectedRoute.landmarks.map((lm) => lm.slug)
  );

  const planTitles = {
    student: {
      en: 'Student Visit Plan',
      ar: 'خطة زيارة دراسية',
      summaryEn: `A learning-focused route in ${prefs.city} using student routes and educational stops.`,
     summaryAr: `مسار تعليمي في ${prefs.cityAr || prefs.city} باستخدام مسارات الطلاب ومحطات تعليمية.`,
    },
    family: {
      en: prefs.familyMode ? 'Personalized Family Day' : 'Family Visit Plan',
      ar: prefs.familyMode ? 'يوم عائلي مخصص' : 'خطة زيارة عائلية',
      summaryEn: prefs.familyMode
        ? `A family route in ${prefs.city} tailored for ${prefs.adults} adult(s) and ${prefs.children} child(ren), prioritizing ${prefs.walkingTolerance} walking effort and comfortable stops.`
        : `A comfortable family route in ${prefs.city} with easy-paced, family-friendly stops.`,
      summaryAr: prefs.familyMode
        ? `مسار عائلي مخصص في ${prefs.cityAr || prefs.city} لـ ${prefs.adults} بالغ و${prefs.children} طفل، مع أولوية للمشي ${prefs.walkingTolerance === 'low' ? 'السهل جداً' : prefs.walkingTolerance === 'moderate' ? 'المتوسط' : 'المريح'} والمحطات المريحة.`
        : `مسار عائلي مريح في ${prefs.cityAr || prefs.city} بمحطات مناسبة للعائلة ووتيرة هادئة.`,
    },
    visitor: {
  en: 'Visitor Visit Plan',
  ar: 'خطة زيارة سياحية',
  summaryEn: `A tailored ${prefs.tripType !== 'balanced' ? prefs.tripType + ' ' : ''}route through ${prefs.city} matched to your preferences.`,
  summaryAr: `مسار ${prefs.tripType !== 'balanced' ? prefs.tripType + ' ' : ''}مخصص في ${prefs.cityAr || prefs.city} حسب تفضيلاتك.`,
},
  };
  const planCopy = planTitles[prefs.role] || planTitles.visitor;

  let weather = null;
  let weatherPlanNote = null;
  try {
    weather = await getJerichoWeather({
  lat: destination?.center_latitude,
  lng: destination?.center_longitude,

  city:
    destination?.title_en ||
    destination?.city ||
    prefs.city,

  cityAr:
    destination?.title_ar ||
    destination?.city_ar ||
    prefs.cityAr ||
    prefs.city,
});
    weatherPlanNote = buildPlanWeatherNote(
      weather,
      prefs,
      selectedRoute.landmarks || []
    );
  } catch (err) {
    console.warn('Weather for plan:', err.message || err);
  }

  return {
    profile: {
      full_name: fullName,
      role: prefs.role,
      city: prefs.city,
      country: prefs.country,
      email: profile?.email || userData?.email || '',
    },
    plan: {
      title: planCopy.en,
      titleAr: planCopy.ar,
      summary: planCopy.summaryEn,
      summaryAr: planCopy.summaryAr,
      selectedRouteId,
      preferences: {
        duration: prefs.duration,
        budget: prefs.budget,
        tripType: prefs.tripType,
        pace: prefs.pace,
        interests: prefs.interests,
        city: prefs.city,
        country: prefs.country,
        destinationSlug: prefs.destinationSlug,
        familyMode: prefs.familyMode || false,
        familyProfile: prefs.familyMode
          ? {
              adults: prefs.adults,
              children: prefs.children,
              youngestAge: prefs.youngestAge,
              hasStroller: prefs.hasStroller,
              walkingTolerance: prefs.walkingTolerance,
              restBreaks: prefs.restBreaks,
              kidsInterest: prefs.kidsInterest,
            }
          : null,
      },
      familyProfile: prefs.familyMode
        ? {
            adults: prefs.adults,
            children: prefs.children,
            youngestAge: prefs.youngestAge,
            hasStroller: prefs.hasStroller,
            walkingTolerance: prefs.walkingTolerance,
            restBreaks: prefs.restBreaks,
            kidsInterest: prefs.kidsInterest,
          }
        : null,
      routeOptions: uniqueRouteOptions.map((route) => ({
        ...route,
        isDefault: route.id === selectedRouteId,
      })),
      durationLabel: durationMeta.label,
      durationLabelAr: durationMeta.labelAr,
      budgetLabel: budgetMeta.en,
      budgetLabelAr: budgetMeta.ar,
      paceLabel: paceMeta.en,
      paceLabelAr: paceMeta.ar,
      tripStart: selectedRoute.landmarks.length
        ? {
            lat: selectedRoute.landmarks[0].lat,
            lng: selectedRoute.landmarks[0].lng,
            title: selectedRoute.landmarks[0].title,
            titleAr: selectedRoute.landmarks[0].titleAr || '',
            landmarkSlug: selectedRoute.landmarks[0].slug || null,
          }
        : null,
      destination: {
        city: prefs.city,
        country: prefs.country,
        destinationSlug: prefs.destinationSlug,
        center,
      },
      userOrigin: {
        city: prefs.userOriginCity || null,
        country: prefs.userOriginCountry || null,
      },
      map: {
        center,
        zoom: destination?.default_zoom || 14,
        route: selectedRoute.points,
        routes: routeOptions.map((route) => ({
          id: route.id,
          title: route.title,
          titleAr: route.titleAr,
          summary: route.summary,
          summaryAr: route.summaryAr,
          routeKind: route.routeKind,
          tripType: route.tripType,
          accent: route.accent,
          points: route.points,
          landmarks: route.landmarks,
          itinerary: route.itinerary,
          experiences: route.experiences || [],
          isDefault: route.id === selectedRouteId,
          durationLabel: route.durationLabel,
          budgetLabel: route.budgetLabel,
          paceLabel: route.paceLabel,
        })),
        landmarks: uniqueRouteOptions.flatMap((route) => route.landmarks),
        essentialServices,
        vendorShops,
        markers: selectedRoute.landmarks.map((item, index) => ({
          id: `${selectedRoute.id}-${index + 1}`,
          title: item.title,
          subtitle: enrichedItinerary[index]?.subtitle || item.subtitle,
          lat: item.lat,
          lng: item.lng,
          label: item.label,
          routeId: selectedRoute.id,
        })),
      },
      itinerary: enrichedItinerary,
      experiences: routeExperiences,
      name: fullName,
      meta: {
        landmarkCount: landmarks.length,
        activityCount: activities.length,
        varietySeed: prefs.varietySeed,
        generatedAt: new Date().toISOString(),
        roleRoutePool: prefs.role,
        appliedRole: prefs.role,
        appliedTripType: prefs.tripType,
      },
      weather: weather
        ? {
            ...weather,
            planNote: weatherPlanNote,
          }
        : null,
    },
  };
}

function buildDynamicRouteTemplates(prefs) {
  const role = ['student', 'family', 'visitor'].includes(prefs.role)
    ? prefs.role
    : 'visitor';
  const variants = [
    { suffix: 'auto', trip_type: 'balanced', kind: `${role}-route`, min: 3, max: 5 },
    { suffix: 'heritage', trip_type: 'heritage', kind: 'heritage-route', min: 3, max: 4 },
    { suffix: 'scenic', trip_type: 'scenic', kind: 'scenic-route', min: 3, max: 4 },
    { suffix: 'short', trip_type: 'quick', kind: 'quick-route', min: 2, max: 3 },
  ];

  if (prefs.duration === 'short') {
    return variants.filter((v) => v.suffix === 'short' || v.suffix === 'auto');
  }

  return variants.map((v) => ({
    id: `${role}_${v.suffix}`,
    title_en: v.suffix === 'auto' ? 'Recommended Route' : `${capitalize(v.trip_type)} Route`,
    title_ar:
      v.suffix === 'auto'
        ? 'المسار المقترح'
        : `مسار ${v.trip_type === 'heritage' ? 'التراث' : v.trip_type === 'scenic' ? 'السياحي' : 'مختصر'}`,
    summary_en: `Dynamically composed ${v.trip_type} route.`,
    summary_ar: `مسار ${v.trip_type} مُنشأ ديناميكيًا.`,
    route_kind: v.kind,
    trip_type: v.trip_type,
    accent_color: ROUTE_ACCENTS[v.trip_type] || '#4FD1C5',
    min_stops: v.min,
    max_stops: v.max,
    app_route_landmarks: [],
  }));
}

function capitalize(value) {
  return String(value || '').charAt(0).toUpperCase() + String(value || '').slice(1);
}

function emptyPlanResponse(fullName, profile, userData, reason) {
  const role = String(profile?.role || 'visitor').toLowerCase();
  return {
    profile: {
      full_name: fullName,
      role,
      city: profile?.city || '',
      country: profile?.country || '',
      email: profile?.email || userData?.email || '',
    },
    plan: {
      title: 'Visit Plan',
      summary: reason,
      selectedRouteId: null,
      preferences: {},
      routeOptions: [],
      durationLabel: '',
      budgetLabel: '',
      paceLabel: '',
      map: { center: { lat: 31.868, lng: 35.45 }, zoom: 14, route: [], routes: [], landmarks: [], markers: [] },
      itinerary: [],
      experiences: [],
      name: fullName,
      meta: { empty: true, reason },
    },
  };
}

module.exports = {
  buildVisitPlan,
  parseInterests,
};
