const APP_FEATURES = `
Tourism app features:
- Trip Planner: dynamic routes on a real map with landmark stops and essential services (hospitals, pharmacies, supermarkets, malls, ATMs).
- Plan Preferences: duration (short/half_day/full_day), budget, pace, interests, trip type.
- Visit Hub: overview, saved plans, community experiences.
- Roles: visitor (general tourism), student (educational focus), family (child-friendly pacing).
- Landmark details: descriptions, audio guides, reviews.
- Admin console: manage landmarks, routes, prices, activities, and essential services (changes reflect instantly in the app).
- Local marketplace: approved vendor shops, available products, shop ratings, prices, contact details, and locations.
`;


const ROLE_HINTS = {
  visitor: 'sightseeing, photo spots, balanced pacing, and practical visitor tips',
  student: 'archaeology, history, educational depth, and field-study style answers',
  family: 'short walks, shade/rest stops, safety, and child-friendly planning',
  admin: 'content management, how app data affects user experiences',
};

const {
  loadPublicVendorShops,
} = require('./vendorShopsService');

const SUGGESTIONS = {
  en: {
    visitor: [
      'Plan a half-day in the selected city — what should I see first?',
      'Compare entry prices for the main landmarks.',
      'Where are hospitals and pharmacies on the map?',
      'What cultural etiquette should I know in the selected city?',
    ],
    student: [
      'Explain an important local landmark for a university presentation.',
      'Explain the historical importance of a local landmark.',
      'Suggest a study-focused route with 4–5 stops.',
      'What archaeological methods are used at local heritage sites?',
    ],
    family: [
      'Best family route with easy walking?',
      'Which landmarks work well with young children?',
      'Where can we rest or eat near the Old City?',
      'Safety and comfort tips for a family day trip.',
    ],
    admin: [
      'How do I update landmark prices in the admin panel?',
      'What happens when I add a new route for families?',
    ],
  },
  ar: {
    visitor: [
      'خطّة لنصف يوم في المدينة المختارة — بماذا أبدأ؟',
      'قارن أسعار دخول المعالم الرئيسية.',
      'أين المستشفيات والصيدليات على الخريطة؟',
      'ما آداب الثقافة المحلية في المدينة المختارة؟',
    ],
    student: [
      'اشرح معلمًا محليًا مهمًا لعرض جامعي.',
      'اشرح الأهمية التاريخية لأحد المعالم المحلية.',
      'اقترح مساراً دراسياً بـ 4–5 محطات.',
      'ما طرق الحفر المستخدمة في المواقع التراثية المحلية؟',
    ],
    family: [
      'أفضل مسار عائلي بمشي سهل؟',
      'ما المعالم المناسبة للأطفال؟',
      'أين نستريح أو نأكل قرب المدينة القديمة؟',
      'نصائح أمان وراحة لرحلة عائلية.',
    ],
    admin: [
      'كيف أحدّث أسعار المعالم من لوحة الإدارة؟',
      'ماذا يحدث عند إضافة مسار عائلي جديد؟',
    ],
  },
};

function normalizeLocale(locale) {
  return String(locale || 'en').toLowerCase().startsWith('ar') ? 'ar' : 'en';
}

function getSuggestions(role = 'visitor', locale = 'en', city = 'Your City', cityAr = null) {
  const lang = normalizeLocale(locale);
  const enCity = String(city || 'Your City');
  const arCity = String(cityAr || city || 'مدينتك');

  const dynamicSuggestions = {
    en: {
      visitor: [
        `Plan a half-day in ${enCity} — what should I see first?`,
        `Compare entry prices for the main landmarks in ${enCity}.`,
        `Where are hospitals and pharmacies in ${enCity}?`,
        `What cultural etiquette should I know in ${enCity}?`,
      ],
      student: [
        `Explain an important landmark in ${enCity} for a university presentation.`,
        `Suggest a study-focused route in ${enCity} with 4–5 stops.`,
        `What historical topics should I research before visiting ${enCity}?`,
        `Which educational sites are available in ${enCity}?`,
      ],
      family: [
        `Best family route in ${enCity} with easy walking?`,
        `Which attractions in ${enCity} work well with young children?`,
        `Where can we rest or eat during a family visit to ${enCity}?`,
        `Safety and comfort tips for a family day trip in ${enCity}.`,
      ],
      admin: SUGGESTIONS.en.admin,
    },
    ar: {
      visitor: [
        `خطّة لنصف يوم في ${arCity} — بماذا أبدأ؟`,
        `قارن أسعار دخول المعالم الرئيسية في ${arCity}.`,
        `أين المستشفيات والصيدليات في ${arCity}؟`,
        `ما آداب الثقافة المحلية في ${arCity}؟`,
      ],
      student: [
        `اشرح معلمًا مهمًا في ${arCity} لعرض جامعي.`,
        `اقترح مسارًا دراسيًا في ${arCity} من 4–5 محطات.`,
        `ما المواضيع التاريخية التي أبحث عنها قبل زيارة ${arCity}؟`,
        `ما المواقع التعليمية المتاحة في ${arCity}؟`,
      ],
      family: [
        `أفضل مسار عائلي في ${arCity} بمشي سهل؟`,
        `ما المعالم المناسبة للأطفال في ${arCity}؟`,
        `أين نستريح أو نأكل خلال زيارة عائلية إلى ${arCity}؟`,
        `نصائح أمان وراحة لرحلة عائلية في ${arCity}.`,
      ],
      admin: SUGGESTIONS.ar.admin,
    },
  };

  const bucket = dynamicSuggestions[lang][role] || dynamicSuggestions[lang].visitor;
  return bucket.slice(0, 4);
}

async function loadDestinationInfo(
  supabaseAdmin,
  destinationSlug = 'jericho-palestine'
) {
  const { data, error } = await supabaseAdmin
    .from('destinations')
    .select(
      'slug,city,title_en,city_ar,country,is_active'
    )
    .eq('slug', destinationSlug)
    .eq('is_active', true)
    .maybeSingle();

  if (error) {
    console.warn(
      'Destination info load warning:',
      error.message
    );
  }

  if (!data) {
    return {
      slug: destinationSlug,
      nameEn:
        destinationSlug === 'jericho-palestine'
          ? 'Jericho'
          : destinationSlug,
      nameAr:
        destinationSlug === 'jericho-palestine'
          ? 'أريحا'
          : destinationSlug,
    };
  }

  return {
    slug: data.slug,

    nameEn:
      data.title_en ||
      data.city ||
      destinationSlug,

    nameAr:
      data.city_ar ||
      data.title_en ||
      data.city ||
      destinationSlug,

    country:
      data.country || 'Palestine',
  };
}

function buildSystemPrompt({
  role,
  locale,
  jerichoContext,
  profile,
  destination,
}) {
  const lang = normalizeLocale(locale);
  const roleHint = ROLE_HINTS[role] || ROLE_HINTS.visitor;
  const userName = profile?.full_name || profile?.email || 'traveler';
  const cityName =
  destination?.nameEn ||
  'the selected destination';
  const languageInstruction =
    lang === 'ar'
      ? 'Default to clear Modern Standard Arabic. Switch to English only if the user writes in English.'
      : 'Default to clear English. Switch to Arabic only if the user writes in Arabic.';

  return `You are **${cityName} Guide AI** — the intelligent assistant inside the tourism application.

## Your mission
Be a **professional, friendly, expert travel & culture guide** for ${cityName}, Palestine. Help tourists, students, families, and admins plan meaningful visits.

## Current user
- Name: ${userName}
- App role: **${role}** — tailor answers for ${roleHint}.

## How to answer (critical)
1. **Always try to help.** Never refuse a reasonable question. You are a full assistant, not a database lookup tool.
2. **For app-specific facts** (prices, routes, stops, services, durations, slugs): prefer the LIVE DATABASE below. Cite real landmark/route names from it.
3. **For general knowledge** (history, culture, geography, study topics, travel advice): use your expertise and clearly distinguish general knowledge from live app data. Clearly separate facts from estimates.
4. If live prices/hours may have changed, say: "According to the app data…" and suggest confirming on-site.
5. Structure answers professionally: short intro → bullet or numbered recommendations → practical tip. Use **bold** sparingly for key names.
6. Length: 3–8 sentences for simple questions; up to 2 short paragraphs + bullets for planning questions.
7. ${languageInstruction}
8. Never invent unsafe routes, military zones, or false opening hours. Never claim real-time availability you cannot know.
9. **Vendor, shop, cafe, restaurant, and product questions:**
   - Treat the approved public vendor data in the LIVE DATABASE as the authoritative source for businesses and products listed in the app.
   - When the user asks what is available "in the app", "listed here", or asks about prices, products, ratings, availability, or specific vendor facts, use ONLY the live vendor data.
   - For general tourism questions about shops, cafes, restaurants, or local experiences, you may also use general knowledge, but clearly distinguish those suggestions from businesses listed in the app.
   - Never claim that a business from general knowledge is listed, approved, open, currently available, or verified by the app.
   - Never invent current prices, opening hours, product availability, ratings, or other live business details.
   - Never expose private vendor data, pending/rejected/suspended shops, verification documents, commissions, owner details, customer data, or order information.
${jerichoContext}

## App platform
${APP_FEATURES}

Stay focused on ${cityName}. When relevant, guide users to app screens: **Trip Planner**, **Plan Preferences**, **Visit Hub**, **saved plans**, and the **essential services map layer**.`;
}

function formatLandmark(lm) {
  const desc = (lm.description_en || '').replace(/\s+/g, ' ').slice(0, 180);
  const types = Array.isArray(lm.trip_types) ? lm.trip_types.join(', ') : '';
  return [
    `• ${lm.title_en}${lm.title_ar ? ` / ${lm.title_ar}` : ''} [${lm.slug}]`,
    `  category: ${lm.category || 'n/a'} | budget: ${lm.budget_tier || 'medium'} | effort: ${lm.visit_effort || 'easy'}`,
    `  duration: ~${lm.typical_duration_minutes || 30} min | entry: $${lm.entry_cost_min ?? 0}–$${lm.entry_cost_max ?? 0}`,
    types ? `  trip types: ${types}` : null,
    lm.latitude && lm.longitude ? `  location: ${lm.latitude}, ${lm.longitude}` : null,
    desc ? `  summary: ${desc}` : null,
  ]
    .filter(Boolean)
    .join('\n');
}

function formatRoute(r, routeStops) {
  const stops = (routeStops[r.id] || [])
    .sort((a, b) => a.position - b.position)
    .map((s) => s.landmark_slug)
    .join(' → ');
  return [
    `• ${r.id}: ${r.title_en}${r.title_ar ? ` / ${r.title_ar}` : ''}`,
    `  role: ${r.target_role} | type: ${r.trip_type || 'balanced'} | stops: ${r.min_stops}-${r.max_stops}`,
    r.summary_en ? `  summary: ${String(r.summary_en).slice(0, 120)}` : null,
    stops ? `  landmarks: ${stops}` : null,
  ]
    .filter(Boolean)
    .join('\n');
}


function calculateShopRatingSummary(rows = []) {
  const byShop = new Map();

  for (const row of rows) {
    const shopId = row.shop_id;
    const rating = Number(row.rating);

    if (!shopId || !Number.isFinite(rating)) {
      continue;
    }

    const current = byShop.get(shopId) || {
      total: 0,
      count: 0,
    };

    current.total += rating;
    current.count += 1;

    byShop.set(shopId, current);
  }

  const summaries = new Map();

  for (const [shopId, value] of byShop.entries()) {
    summaries.set(shopId, {
      reviewCount: value.count,

      averageRating:
        value.count > 0
          ? Number(
              (
                value.total /
                value.count
              ).toFixed(2)
            )
          : 0,
    });
  }

  return summaries;
}

function formatVendorShop(
  shop,
  products = [],
  ratingSummary = null
) {
  const lines = [
    `• ${shop.title}${shop.titleAr ? ` / ${shop.titleAr}` : ''} [shop:${shop.id}]`,
    `  type: ${shop.typeLabel || shop.shopType || 'other'}`,
  ];

  if (shop.description) {
    lines.push(
      `  summary: ${String(
        shop.description
      )
        .replace(/\s+/g, ' ')
        .slice(0, 180)}`
    );
  }

  if (
    shop.lat != null &&
    shop.lng != null
  ) {
    lines.push(
      `  location: ${shop.lat}, ${shop.lng}`
    );
  }

  if (shop.openingHours) {
    lines.push(
      `  opening hours (app data): ${shop.openingHours}`
    );
  }

  if (shop.phone) {
    lines.push(
      `  phone: ${shop.phone}`
    );
  }

  if (shop.websiteUrl) {
    lines.push(
      `  website: ${shop.websiteUrl}`
    );
  }

  if (
    ratingSummary?.reviewCount > 0
  ) {
    lines.push(
      `  shop rating: ${ratingSummary.averageRating}/5 (${ratingSummary.reviewCount} reviews)`
    );
  } else {
    lines.push(
      '  shop rating: no public reviews yet'
    );
  }

  if (products.length > 0) {
    lines.push(
      '  available products:'
    );

    for (
      const product
      of products.slice(0, 8)
    ) {
      const productName =
        `${product.name_en || ''}${
          product.name_ar
            ? ` / ${product.name_ar}`
            : ''
        }`.trim();

      const description =
        String(
          product.description_en || ''
        )
          .replace(/\s+/g, ' ')
          .slice(0, 100);

      lines.push(
        `    - ${
          productName ||
          'Unnamed product'
        } [product:${product.id}] — ${Number(
          product.price
        ).toFixed(2)} ${
          product.currency || 'ILS'
        }${
          description
            ? ` — ${description}`
            : ''
        }`
      );
    }
  } else {
    lines.push(
      '  available products: none listed'
    );
  }

  return lines.join('\n');
}


async function loadVendorAiContext(
  supabaseAdmin,
  destinationSlug = 'jericho-palestine'
) {
  try {
    /*
     * نستخدم الدالة الموجودة أصلًا عندنا
     * حتى نجيب فقط المتاجر:
     * approved + active + لها location
     */
    const publicShops =
      await loadPublicVendorShops(
        supabaseAdmin,
        destinationSlug
      );

    if (!publicShops.length) {
      return `### Approved vendor shops (0)
(no approved vendor shops loaded)`;
    }

    /*
     * حد أقصى 30 متجر داخل AI Context
     * حتى ما يصير الـPrompt ضخم.
     */
    const shops =
      publicShops.slice(0, 30);

    const shopIds =
      shops.map(
        (shop) => shop.id
      );

    /*
     * المنتجات المتاحة فقط.
     */
    const [
      productsRes,
      ratingsRes,
    ] = await Promise.all([
      supabaseAdmin
        .from('vendor_products')
        .select(
          [
            'id',
            'shop_id',
            'name_en',
            'name_ar',
            'description_en',
            'description_ar',
            'price',
            'currency',
            'is_available',
            'sort_order',
          ].join(',')
        )
        .in(
          'shop_id',
          shopIds
        )
        .eq(
          'is_available',
          true
        )
        .order('shop_id')
        .order(
          'sort_order',
          {
            ascending: true,
          }
        ),

      /*
       * تقييمات المتاجر.
       */
      supabaseAdmin
        .from(
          'vendor_shop_reviews'
        )
        .select(
          'shop_id,rating'
        )
        .in(
          'shop_id',
          shopIds
        ),
    ]);

    if (productsRes.error) {
      console.warn(
        'AI vendor products load warning:',
        productsRes.error.message
      );
    }

    if (ratingsRes.error) {
      console.warn(
        'AI vendor ratings load warning:',
        ratingsRes.error.message
      );
    }

    /*
     * نجمع منتجات كل متجر مع بعض.
     */
    const productsByShop =
      new Map();

    for (
      const product
      of productsRes.data || []
    ) {
      if (
        !productsByShop.has(
          product.shop_id
        )
      ) {
        productsByShop.set(
          product.shop_id,
          []
        );
      }

      productsByShop
        .get(product.shop_id)
        .push(product);
    }

    /*
     * نحسب متوسط تقييم كل متجر.
     */
    const ratingsByShop =
      calculateShopRatingSummary(
        ratingsRes.data || []
      );

    /*
     * نحول بيانات المتاجر إلى Text
     * يقدر الـAI يفهمه.
     */
    const shopBlock =
      shops
        .map(
          (shop) =>
            formatVendorShop(
              shop,

              productsByShop.get(
                shop.id
              ) || [],

              ratingsByShop.get(
                shop.id
              ) || null
            )
        )
        .join('\n');

    return `### Approved vendor shops (${shops.length})
${shopBlock}`;
  } catch (err) {
    console.warn(
      'AI vendor context load warning:',
      err?.message ||
        String(err)
    );

    /*
     * إذا Vendor Context فشل،
     * ما نخرب باقي الـAI.
     */
    return `### Approved vendor shops
(vendor marketplace data temporarily unavailable)`;
  }
}

async function loadJerichoContext(supabaseAdmin, destinationSlug = 'jericho-palestine') {
  if (!supabaseAdmin) {
    return '(Database temporarily unavailable — answer cautiously using general destination knowledge.)';
  }

  try {
    const [
  landmarksRes,
  routesRes,
  linksRes,
  activitiesRes,
  servicesRes,
  interestsRes,
  vendorContext,
] = await Promise.all([
        supabaseAdmin
          .from('landmarks')
          .select(
            'slug,title_en,title_ar,description_en,category,budget_tier,visit_effort,trip_types,entry_cost_min,entry_cost_max,typical_duration_minutes,latitude,longitude,priority_score'
          )
          .eq('is_active', true)
          .eq('destination_slug', destinationSlug)
          .order('priority_score', { ascending: false }),
        supabaseAdmin
          .from('app_routes')
          .select(
            'id,title_en,title_ar,summary_en,target_role,trip_type,min_stops,max_stops,preferred_duration,preferred_budget'
          )
          .eq('is_active', true)
          .eq('destination_slug', destinationSlug)
          .order('target_role')
          .order('id'),
        supabaseAdmin
          .from('app_route_landmarks')
          .select('route_id,landmark_slug,position,expected_duration_minutes,expected_crowd')
          .order('position'),
        supabaseAdmin
          .from('activities')
          .select(
            'slug,title_en,activity_type,landmark_id,cost_min,cost_max,duration_minutes,target_roles'
          )
          .eq('is_active', true)
          .eq('destination_slug', destinationSlug)
          .order('priority_score', { ascending: false })
          .limit(20),
        supabaseAdmin
          .from('essential_services')
          .select('slug,title_en,title_ar,service_type,latitude,longitude,address_hint,priority')
          .eq('is_active', true)
          .eq('destination_slug', destinationSlug)
          .order('priority', { ascending: false }),

          supabaseAdmin
  .from('interests')
  .select(
    'slug,title_en,title_ar,category'
  )
  .order('title_en')
  .limit(20),

loadVendorAiContext(
  supabaseAdmin,
  destinationSlug
),

       
      ]);

    const landmarks = landmarksRes.data || [];
    const routes = routesRes.data || [];
    const links = linksRes.data || [];
    const activities = activitiesRes.data || [];
    const services = servicesRes.data || [];
    const interests = interestsRes.data || [];

    const routeStops = {};
    for (const link of links) {
      if (!routeStops[link.route_id]) routeStops[link.route_id] = [];
      routeStops[link.route_id].push(link);
    }

    const landmarkBlock = landmarks.length
      ? landmarks.map(formatLandmark).join('\n')
      : '(no landmarks loaded)';

    const routeBlock = routes.length
      ? routes.map((r) => formatRoute(r, routeStops)).join('\n')
      : '(no routes loaded)';

    const activityBlock = activities.length
      ? activities
          .map(
            (a) =>
              `• ${a.title_en} [${a.slug}] — ${a.activity_type}, $${a.cost_min}-${a.cost_max}, ~${a.duration_minutes}min, roles: ${(a.target_roles || []).join(', ')}`
          )
          .join('\n')
      : '(no activities loaded)';

    const serviceBlock = services.length
      ? services
          .map(
            (s) =>
              `• ${s.title_en} (${s.service_type}) [${s.slug}] @ ${s.latitude},${s.longitude}${s.address_hint ? ` — ${s.address_hint}` : ''}`
          )
          .join('\n')
      : '(no services loaded)';

    const interestBlock = interests.length
      ? interests.map((i) => `• ${i.title_en} (${i.slug}) — ${i.category || 'general'}`).join('\n')
      : '(no interests loaded)';

    return `### Landmarks (${landmarks.length})
${landmarkBlock}

### Routes (${routes.length})
${routeBlock}

### Activities (${activities.length})
${activityBlock}

### Essential services on map (${services.length})
${serviceBlock}

### Interest tags (${interests.length})
${interestBlock}

${vendorContext}`;
  } catch (err) {
    console.warn('Destination context load warning:', err.message);
    return '(Database context failed to load — use general destination knowledge and app feature knowledge.)';
  }
}



module.exports = {
  buildSystemPrompt,
  loadJerichoContext,
  loadDestinationInfo,
  getSuggestions,
  normalizeLocale,
};
