const fetch = (...args) => import('node-fetch').then(({ default: f }) => f(...args));

async function buildRoadRouteGeometry(points) {
  if (!Array.isArray(points) || points.length < 2) {
    return { points: points || [], distance: null, duration: null };
  }

  const coordinateString = points
    .map((point) => `${point.lng},${point.lat}`)
    .join(';');

  const endpoint = `https://router.project-osrm.org/route/v1/walking/${coordinateString}?overview=full&geometries=geojson&steps=false`;

  try {
    const response = await fetch(endpoint, {
      headers: { 'User-Agent': 'VisitJericho/1.0' },
    });

    if (!response.ok) {
      return { points: points || [], distance: null, duration: null };
    }

    const data = await response.json();
    const route = data?.routes?.[0];
    const geometry = route?.geometry?.coordinates;
    const distance = route?.distance;
    const duration = route?.duration;

    if (!Array.isArray(geometry) || geometry.length < 2) {
      return {
        points: points || [],
        distance: distance || null,
        duration: duration || null,
      };
    }

    return {
      points: geometry.map(([lng, lat]) => ({ lat, lng })),
      distance: typeof distance === 'number' ? distance : null,
      duration: typeof duration === 'number' ? duration : null,
    };
  } catch (error) {
    console.warn('Road geometry fallback:', error.message || error);
    return { points: points || [], distance: null, duration: null };
  }
}

function haversineMeters(a, b) {
  if (!a || !b) return 0;
  const toRad = (v) => (v * Math.PI) / 180;
  const R = 6371000;
  const dLat = toRad(b.lat - a.lat);
  const dLon = toRad(b.lng - a.lng);
  const lat1 = toRad(a.lat);
  const lat2 = toRad(b.lat);
  const sinDLat = Math.sin(dLat / 2);
  const sinDLon = Math.sin(dLon / 2);
  const aHarv = sinDLat * sinDLat + sinDLon * sinDLon * Math.cos(lat1) * Math.cos(lat2);
  const c = 2 * Math.atan2(Math.sqrt(aHarv), Math.sqrt(1 - aHarv));
  return R * c;
}

function attachItineraryTravelEstimates(itinerary) {
  if (!Array.isArray(itinerary) || itinerary.length === 0) return itinerary;
  const enriched = [];
  for (let i = 0; i < itinerary.length; i++) {
    const item = { ...itinerary[i] };
    if (i === 0) {
      item.travelFromPrevMeters = null;
      item.travelFromPrevMinutes = null;
    } else {
      const prev = itinerary[i - 1];
      const meters = haversineMeters(
        { lat: prev.lat, lng: prev.lng },
        { lat: item.lat, lng: item.lng }
      );
      const minutes = Math.max(1, Math.round((meters / 1000) / 5 * 60));
      item.travelFromPrevMeters = Math.round(meters);
      item.travelFromPrevMinutes = minutes;
    }
    enriched.push(item);
  }
  return enriched;
}

function orderByNearestNeighbor(landmarks, startPoint) {
  if (!landmarks.length) return [];
  const remaining = [...landmarks];
  const ordered = [];
  let current = startPoint || {
    lat: remaining[0].latitude,
    lng: remaining[0].longitude,
  };

  while (remaining.length) {
    let bestIdx = 0;
    let bestDist = Infinity;
    for (let i = 0; i < remaining.length; i++) {
      const dist = haversineMeters(current, {
        lat: remaining[i].latitude,
        lng: remaining[i].longitude,
      });
      if (dist < bestDist) {
        bestDist = dist;
        bestIdx = i;
      }
    }
    const next = remaining.splice(bestIdx, 1)[0];
    ordered.push(next);
    current = { lat: next.latitude, lng: next.longitude };
  }
  return ordered;
}

module.exports = {
  buildRoadRouteGeometry,
  haversineMeters,
  attachItineraryTravelEstimates,
  orderByNearestNeighbor,
};
