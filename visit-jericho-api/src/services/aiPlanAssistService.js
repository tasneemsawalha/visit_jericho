const { createChatCompletion, isConfigured } = require('./sambanovaService');
const { buildVisitPlan } = require('./visitPlanService');
const { getJerichoWeather, buildPlanWeatherNote } = require('./weatherService');
const { normalizeLocale } = require('./chatContextService');
const {
  deriveSessionTitle,
  getOwnedSession,
  createSession,
} = require('./aiChatService');

const ALLOWED = {
  duration: new Set(['short', 'half_day', 'full_day']),
  budget: new Set(['low', 'medium', 'high', 'flexible']),
  tripType: new Set([
    'balanced',
    'heritage',
    'scenic',
    'cultural',
    'family',
    'educational',
    'adventure',
    'quick',
  ]),
  pace: new Set(['relaxed', 'easy', 'moderate', 'intensive']),
};

const ROLE_DEFAULTS = {
  visitor: { tripType: 'balanced', pace: 'easy', duration: 'half_day', budget: 'medium' },
  student: { tripType: 'educational', pace: 'moderate', duration: 'half_day', budget: 'medium' },
  family: { tripType: 'family', pace: 'relaxed', duration: 'half_day', budget: 'medium' },
  admin: { tripType: 'balanced', pace: 'easy', duration: 'half_day', budget: 'medium' },
};

function parseJsonFromLlm(text) {
  const raw = String(text || '').trim();
  const fenced = raw.match(/```(?:json)?\s*([\s\S]*?)```/i);
  const candidate = (fenced ? fenced[1] : raw).trim();
  try {
    return JSON.parse(candidate);
  } catch {
    const start = candidate.indexOf('{');
    const end = candidate.lastIndexOf('}');
    if (start >= 0 && end > start) {
      try {
        return JSON.parse(candidate.slice(start, end + 1));
      } catch {
        return null;
      }
    }
    return null;
  }
}

function pickAllowed(value, allowedSet, fallback) {
  const v = String(value || '').trim();
  return allowedSet.has(v) ? v : fallback;
}

function sanitizeInterestSlugs(slugs, validSlugs) {
  const valid = new Set(validSlugs);
  return (Array.isArray(slugs) ? slugs : [])
    .map((s) => String(s || '').trim())
    .filter((s) => s && valid.has(s))
    .slice(0, 8);
}

async function loadInterests(supabaseAdmin) {
  const { data } = await supabaseAdmin
    .from('interests')
    .select('slug, title_en, title_ar, category')
    .order('title_en');
  return data || [];
}

async function extractPreferences(message, role, locale, interests) {
  const interestLines = interests
    .map((i) => `- ${i.slug}: ${i.title_en}${i.title_ar ? ` / ${i.title_ar}` : ''}`)
    .join('\n');

  const system = `You extract structured trip-planning preferences from user messages for the tourism app.
Return ONLY a single JSON object (no markdown, no commentary) with this shape:
{
  "wantsPlan": boolean,
  "duration": "short" | "half_day" | "full_day" | null,
  "budget": "low" | "medium" | "high" | "flexible" | null,
  "tripType": "balanced" | "heritage" | "scenic" | "cultural" | "family" | "educational" | "adventure" | "quick" | null,
  "pace": "relaxed" | "easy" | "moderate" | "intensive" | null,
  "interestSlugs": string[],
  "reason": "short note in English about what you understood"
}

Rules:
- wantsPlan=true when the user asks for a route, itinerary, visit plan, schedule, or "what should I see".
- Infer reasonable values from natural language (Arabic or English).
- "نصف يوم" / "half day" → half_day; "يوم كامل" / "full day" → full_day; "ساعتين" / "quick" → short.
- Low budget / رخيص → low; luxury / فاخر → high.
- Only use interest slugs from the list below. Empty array if none match.
- Use null for fields you cannot infer (do not guess wildly).

User role: ${role}
Locale hint: ${locale}

Available interest slugs:
${interestLines || '(none)'}`;

  const { content } = await createChatCompletion(
    [
      { role: 'system', content: system },
      { role: 'user', content: message },
    ],
    { temperature: 0.1, maxTokens: 500 }
  );

  return parseJsonFromLlm(content) || { wantsPlan: false };
}

function mergeExtractedPrefs(extracted, role) {
  const defaults = ROLE_DEFAULTS[role] || ROLE_DEFAULTS.visitor;
  return {
    duration: pickAllowed(extracted.duration, ALLOWED.duration, defaults.duration),
    budget: pickAllowed(extracted.budget, ALLOWED.budget, defaults.budget),
    tripType: pickAllowed(extracted.tripType, ALLOWED.tripType, defaults.tripType),
    pace: pickAllowed(extracted.pace, ALLOWED.pace, defaults.pace),
    interests: [],
  };
}

async function saveUserPreferences(supabaseAdmin, profileId, prefs) {
  const payload = {
    profile_id: profileId,
    preferred_duration: prefs.duration,
    preferred_budget: prefs.budget,
    preferred_trip_type: prefs.tripType,
    preferred_pace: prefs.pace,
    interest_slugs: prefs.interests,
    updated_at: new Date().toISOString(),
  };

  const { error } = await supabaseAdmin
    .from('user_plan_preferences')
    .upsert([payload], { onConflict: 'profile_id' });

  if (error) throw error;
}

function summarizePlan(planData, locale) {
  const plan = planData?.plan;
  if (!plan || plan.meta?.empty) return null;

  const routeId = plan.selectedRouteId;
  const route =
    (plan.routeOptions || []).find((r) => r.id === routeId) || plan.routeOptions?.[0];
  if (!route) return null;

  const landmarks = (route.landmarks || []).map((lm) => ({
    slug: lm.slug,
    title: lm.title || lm.title_en || lm.slug,
    titleAr: lm.titleAr || lm.title_ar || '',
  }));

  const costLabel = route.budgetLabel || route.budgetLabelAr || '';

  const isAr = locale === 'ar';
  return {
    routeId: route.id,
    routeTitle: route.title || route.title_en || route.id,
    routeTitleAr: route.titleAr || route.title_ar || '',
    landmarks,
    stopCount: landmarks.length,
    durationLabel: isAr
      ? route.durationLabelAr || route.durationLabel || plan.durationLabelAr
      : route.durationLabel || plan.durationLabel,
    budgetLabel: isAr
      ? route.budgetLabelAr || route.budgetLabel || plan.budgetLabelAr
      : route.budgetLabel || plan.budgetLabel,
    paceLabel: isAr
      ? route.paceLabelAr || route.paceLabel || plan.paceLabelAr
      : route.paceLabel || plan.paceLabel,
    estimatedCostLabel: costLabel,
    estimatedCostMin: 0,
    estimatedCostMax: 0,
    preferences: plan.preferences || {},
  };
}

function buildTemplateReply(prefs, summary, locale, wantsPlan, weatherNote) {
  const isAr = locale === 'ar';
  if (!wantsPlan) {
    return isAr
      ? 'صف لي رحلتك بشكل أوضح — مثلاً: "نصف يوم تراثي بميزانية متوسطة للعائلة". سأحوّل طلبك لخطة على الخريطة.'
      : 'Describe your trip more clearly — e.g. "half-day heritage route on a medium budget for my family". I will turn it into a map-ready plan.';
  }

  if (!summary) {
    return isAr
      ? 'فهمت تفضيلاتك، لكن لم أتمكن من بناء مسار من المعالم المتاحة حالياً. جرّب مدة أو نوع رحلة مختلف.'
      : 'I understood your preferences, but could not build a route from the landmarks available right now. Try a different duration or trip type.';
  }

  const stops = summary.landmarks
    .map((lm, i) => {
      const name = isAr && lm.titleAr ? lm.titleAr : lm.title;
      return `${i + 1}. ${name}`;
    })
    .join(isAr ? '\n' : '\n');

  const weatherLine = weatherNote
    ? isAr
      ? weatherNote.ar
      : weatherNote.en
    : null;

  if (isAr) {
    return [
      'جهّزت لك خطة رحلة مبنية على بيانات التطبيق الحقيقية:',
      '',
      `**${summary.routeTitleAr || summary.routeTitle}**`,
      `المدة: ${summary.durationLabel || prefs.duration} · الميزانية: ${summary.budgetLabel || prefs.budget} · الوتيرة: ${summary.paceLabel || prefs.pace}`,
      '',
      'المحطات:',
      stops,
      '',
      summary.estimatedCostMax > 0
        ? `تقدير الدخول: ~$${summary.estimatedCostMin}–$${summary.estimatedCostMax}`
        : summary.estimatedCostLabel
          ? `تقدير التكلفة: ${summary.estimatedCostLabel}`
          : 'تقدير الدخول: مجاني أو غير محدد لبعض المحطات',
      ...(weatherLine ? ['', `🌤️ ${weatherLine}`] : []),
      '',
      'اضغط **عرض على الخريطة** لفتح المسار في مخطط الرحلة.',
    ].join('\n');
  }

  return [
    'I prepared a trip plan using live app data:',
    '',
    `**${summary.routeTitle}**`,
    `Duration: ${summary.durationLabel || prefs.duration} · Budget: ${summary.budgetLabel || prefs.budget} · Pace: ${summary.paceLabel || prefs.pace}`,
    '',
    'Stops:',
    stops,
    '',
    summary.estimatedCostMax > 0
      ? `Estimated entry fees: ~$${summary.estimatedCostMin}–$${summary.estimatedCostMax}`
      : summary.estimatedCostLabel
        ? `Estimated cost: ${summary.estimatedCostLabel}`
        : 'Estimated entry: free or varies by stop',
    ...(weatherLine ? ['', `🌤️ ${weatherLine}`] : []),
    '',
    'Tap **Open on map** to view this route in Trip Planner.',
  ].join('\n');
}

async function persistChatTurn(supabaseAdmin, session, message, reply, profile, locale, role) {
  await supabaseAdmin.from('ai_chat_messages').insert({
    session_id: session.id,
    role: 'user',
    content: message,
  });

  await supabaseAdmin.from('ai_chat_messages').insert({
    session_id: session.id,
    role: 'assistant',
    content: reply,
  });

  const title = session.title === 'New chat' ? deriveSessionTitle(message) : session.title;
  await supabaseAdmin
    .from('ai_chat_sessions')
    .update({
      title,
      updated_at: new Date().toISOString(),
      role_context: role,
      locale,
    })
    .eq('id', session.id);

  return title;
}

async function planAssist(supabaseAdmin, profile, userData, payload) {
  const message = String(payload.message || '').trim();
  if (!message) {
    const err = new Error('message is required');
    err.status = 400;
    throw err;
  }
  if (message.length > 2000) {
    const err = new Error('message is too long');
    err.status = 400;
    throw err;
  }
  if (!isConfigured()) {
    const err = new Error('AI assistant is not configured on the server');
    err.status = 503;
    throw err;
  }

  const locale = normalizeLocale(payload.locale);
  const role = profile.role || payload.role || 'visitor';

  let session = null;
  if (payload.sessionId) {
    session = await getOwnedSession(supabaseAdmin, profile.id, payload.sessionId);
    if (!session) {
      const err = new Error('session not found');
      err.status = 404;
      throw err;
    }
  } else {
    session = await createSession(supabaseAdmin, profile.id, {
      role,
      locale,
      title: deriveSessionTitle(message),
    });
  }

  const interests = await loadInterests(supabaseAdmin);
  const validSlugs = interests.map((i) => i.slug);
  const extracted = await extractPreferences(message, role, locale, interests);

  const wantsPlan = extracted.wantsPlan === true;
  const prefs = mergeExtractedPrefs(extracted, role);
  prefs.interests = sanitizeInterestSlugs(extracted.interestSlugs, validSlugs);

  let planData = null;
  let summary = null;

  if (wantsPlan) {
    await saveUserPreferences(supabaseAdmin, profile.id, prefs);

    planData = await buildVisitPlan(supabaseAdmin, userData, profile, {
      duration: prefs.duration,
      budget: prefs.budget,
      tripType: prefs.tripType,
      pace: prefs.pace,
      interests: prefs.interests.join(','),
    });

    summary = summarizePlan(planData, locale);
  }

  const weatherNote =
    planData?.plan?.weather?.planNote ||
    (planData?.plan?.weather
      ? buildPlanWeatherNote(planData.plan.weather, prefs, summary?.landmarks || [])
      : null);

  const reply = buildTemplateReply(prefs, summary, locale, wantsPlan, weatherNote);
  const title = await persistChatTurn(supabaseAdmin, session, message, reply, profile, locale, role);

  return {
    sessionId: session.id,
    title,
    reply,
    planAssist: summary
      ? {
          applied: true,
          preferences: {
            duration: prefs.duration,
            budget: prefs.budget,
            tripType: prefs.tripType,
            pace: prefs.pace,
            interests: prefs.interests,
          },
          ...summary,
        }
      : {
          applied: false,
          preferences: {
            duration: prefs.duration,
            budget: prefs.budget,
            tripType: prefs.tripType,
            pace: prefs.pace,
            interests: prefs.interests,
          },
          wantsPlan,
        },
  };
}

module.exports = {
  planAssist,
};
