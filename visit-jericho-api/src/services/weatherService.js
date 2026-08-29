const fetch = (...args) => import('node-fetch').then(({ default: f }) => f(...args));

const DEFAULT_DESTINATION = {
  lat: 31.868,
  lng: 35.45,
  city: 'Jericho',
  cityAr: 'أريحا',
};

const CONDITIONS = {
  0: { en: 'Clear sky', ar: 'سماء صافية', icon: 'sunny' },
  1: { en: 'Mainly clear', ar: 'صحو غالباً', icon: 'sunny' },
  2: { en: 'Partly cloudy', ar: 'غائم جزئياً', icon: 'partly_cloudy' },
  3: { en: 'Overcast', ar: 'غائم', icon: 'cloudy' },
  45: { en: 'Foggy', ar: 'ضباب', icon: 'fog' },
  48: { en: 'Foggy', ar: 'ضباب', icon: 'fog' },
  51: { en: 'Light drizzle', ar: 'رذاذ خفيف', icon: 'rain' },
  53: { en: 'Drizzle', ar: 'رذاذ', icon: 'rain' },
  55: { en: 'Heavy drizzle', ar: 'رذاذ غزير', icon: 'rain' },
  61: { en: 'Light rain', ar: 'مطر خفيف', icon: 'rain' },
  63: { en: 'Rain', ar: 'مطر', icon: 'rain' },
  65: { en: 'Heavy rain', ar: 'مطر غزير', icon: 'rain' },
  71: { en: 'Light snow', ar: 'ثلج خفيف', icon: 'snow' },
  80: { en: 'Rain showers', ar: 'زخات مطر', icon: 'rain' },
  95: { en: 'Thunderstorm', ar: 'عاصفة رعدية', icon: 'storm' },
};

function conditionFor(code) {
  return CONDITIONS[code] || { en: 'Variable', ar: 'متقلب', icon: 'cloudy' };
}

function outdoorScore({ temp, precipProb, weatherCode, windKmh, uv }) {
  let score = 82;
  if (temp >= 38) score -= 28;
  else if (temp >= 34) score -= 16;
  else if (temp <= 8) score -= 20;
  if (precipProb >= 70) score -= 35;
  else if (precipProb >= 40) score -= 18;
  if ([61, 63, 65, 80, 95].includes(weatherCode)) score -= 25;
  if (windKmh >= 40) score -= 12;
  if (uv >= 8) score -= 5;
  return Math.max(10, Math.min(100, score));
}

function buildTravelInsight({ temp, precipProb, weatherCode, uv, score, city = 'the city', cityAr = 'المدينة' }) {
  const rainy = precipProb >= 50 || [61, 63, 65, 80, 95].includes(weatherCode);
  const hot = temp >= 34;

  if (rainy) {
    return {
      en: `Rain is likely in ${city} — favor covered attractions and keep a light jacket or umbrella nearby.`,
      ar: `المطر محتمل في ${cityAr} — فضّل الأماكن المغطاة واحتفظ بمعطف خفيف أو مظلة.`,
      tags: ['indoor', 'covered'],
    };
  }
  if (hot) {
    return {
      en: `Warm day in ${city} (${Math.round(temp)}°C) — start early, choose shaded stops before noon, and drink water often.`,
      ar: `يوم دافئ في ${cityAr} (${Math.round(temp)}°م) — ابدأ مبكرًا واختر محطات مظللة قبل الظهر واشرب الماء باستمرار.`,
      tags: ['morning', 'hydration'],
    };
  }
  if (score >= 75) {
    return {
      en: `Excellent weather for outdoor attractions and walking routes in ${city}.`,
      ar: `طقس ممتاز للمعالم الخارجية ومسارات المشي في ${cityAr}.`,
      tags: ['outdoor', 'scenic'],
    };
  }
  return {
    en: `Comfortable conditions in ${city} — balanced routes with short rest stops should work well.`,
    ar: `أجواء مريحة في ${cityAr} — المسارات المتوازنة مع استراحات قصيرة مناسبة.`,
    tags: ['balanced'],
  };
}

function buildPlanWeatherNote(weather, prefs = {}, landmarks = []) {
  if (!weather?.current) return null;

  const insight = weather.travelInsight || buildTravelInsight({
    temp: weather.current.temperature ?? 0,
    precipProb: weather.current.precipProb ?? 0,
    weatherCode: weather.current.weatherCode ?? 0,
    uv: weather.current.uvIndex ?? 0,
    score: weather.outdoorScore ?? 50,
  });

  const outdoorHeavy = ['scenic', 'adventure', 'heritage'].includes(prefs.tripType);
  const hot = (weather.current.temperature ?? 0) >= 34;
  const rainy =
    (weather.current.precipProb ?? 0) >= 50 ||
    [61, 63, 65, 80, 95].includes(weather.current.weatherCode ?? 0);

  let planEn = insight.en;
  let planAr = insight.ar;

  if (rainy && outdoorHeavy) {
    planEn =
      'Rain is likely today — your outdoor-heavy route may feel rushed. Consider shaded stops first or switch to a shorter plan.';
    planAr =
      'المطر محتمل اليوم — مسارك الخارجي قد يكون صعباً. ابدأ بالمحطات المظللة أو اختر خطة أقصر.';
  } else if (hot && prefs.pace !== 'relaxed') {
    planEn = `Warm (${Math.round(weather.current.temperature)}°C) — your ${prefs.pace || 'planned'} pace works better if you start at ${prefs.role === 'student' ? '08:00' : '09:00'} and take water breaks between stops.`;
    planAr = `الجو دافئ (${Math.round(weather.current.temperature)}°م) — وتيرتك ${prefs.pace || 'المخططة'} أفضل مع بداية مبكرة واستراحات ماء بين المحطات.`;
  } else if ((weather.outdoorScore ?? 0) >= 75 && outdoorHeavy) {
    planEn = 'Great day for your scenic/heritage route — outdoor viewpoints and walks should be comfortable now.';
    planAr = 'يوم مناسب لمسارك الخارجي — الإطلالات والجولات المفتوحة مريحة الآن.';
  }

  const stopHints = landmarks.slice(0, 3).map((lm) => lm.title || lm.title_en).filter(Boolean);
  if (stopHints.length) {
    planEn += ` First stops: ${stopHints.join(' → ')}.`;
    planAr += ` أول المحطات: ${stopHints.join(' ← ')}.`;
  }

  return {
    en: planEn,
    ar: planAr,
    outdoorScore: weather.outdoorScore ?? null,
    temperature: weather.current.temperature ?? null,
    condition: weather.current.condition,
    conditionAr: weather.current.conditionAr,
    icon: weather.current.icon,
  };
}

async function getJerichoWeather(destination = DEFAULT_DESTINATION) {
  const resolved = {
    lat: Number(destination?.lat ?? destination?.latitude ?? DEFAULT_DESTINATION.lat),
    lng: Number(destination?.lng ?? destination?.longitude ?? DEFAULT_DESTINATION.lng),
    city: String(destination?.city || DEFAULT_DESTINATION.city),
    cityAr: String(destination?.cityAr || destination?.city_ar || destination?.city || DEFAULT_DESTINATION.cityAr),
  };
  const url = new URL('https://api.open-meteo.com/v1/forecast');
  url.searchParams.set('latitude', String(resolved.lat));
  url.searchParams.set('longitude', String(resolved.lng));
  url.searchParams.set(
    'current',
    'temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m'
  );
  url.searchParams.set(
    'daily',
    'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,uv_index_max'
  );
  url.searchParams.set('timezone', 'Asia/Jerusalem');
  url.searchParams.set('forecast_days', '3');

  const response = await fetch(url.toString());
  const data = await response.json();
  if (!response.ok) {
    const err = new Error(data?.reason || 'Weather service unavailable');
    err.status = 502;
    throw err;
  }

  const current = data.current || {};
  const daily = data.daily || {};
  const code = current.weather_code ?? 0;
  const cond = conditionFor(code);
  const todayPrecip = daily.precipitation_probability_max?.[0] ?? 0;
  const todayUv = daily.uv_index_max?.[0] ?? 0;
  const temp = current.temperature_2m ?? 0;
  const windKmh = current.wind_speed_10m ?? 0;

  const score = outdoorScore({
    temp,
    precipProb: todayPrecip,
    weatherCode: code,
    windKmh,
    uv: todayUv,
  });

  const insight = buildTravelInsight({
    temp,
    precipProb: todayPrecip,
    weatherCode: code,
    uv: todayUv,
    score,
    city: resolved.city,
    cityAr: resolved.cityAr,
  });

  const forecast = [];
  const days = daily.time?.length || 0;
  for (let i = 0; i < Math.min(days, 3); i++) {
    const dayCode = daily.weather_code?.[i] ?? 0;
    const dayCond = conditionFor(dayCode);
    forecast.push({
      date: daily.time[i],
      tempMax: daily.temperature_2m_max?.[i],
      tempMin: daily.temperature_2m_min?.[i],
      precipProb: daily.precipitation_probability_max?.[i],
      uvIndex: daily.uv_index_max?.[i],
      condition: dayCond.en,
      conditionAr: dayCond.ar,
      icon: dayCond.icon,
    });
  }

  return {
    city: resolved.city,
    cityAr: resolved.cityAr,
    latitude: resolved.lat,
    longitude: resolved.lng,
    updatedAt: new Date().toISOString(),
    current: {
      temperature: temp,
      feelsLike: current.apparent_temperature,
      humidity: current.relative_humidity_2m,
      windKmh,
      weatherCode: code,
      condition: cond.en,
      conditionAr: cond.ar,
      icon: cond.icon,
      uvIndex: todayUv,
      precipProb: todayPrecip,
    },
    outdoorScore: score,
    travelInsight: insight,
    forecast,
  };
}

module.exports = { getJerichoWeather, buildPlanWeatherNote, outdoorScore, buildTravelInsight };
