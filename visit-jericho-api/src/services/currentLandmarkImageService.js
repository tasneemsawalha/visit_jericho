const GOOGLE_PLACES_SEARCH_URL =
  'https://places.googleapis.com/v1/places:searchText';

function requireApiKey() {
  const apiKey = process.env.GOOGLE_PLACES_API_KEY;

  if (!apiKey) {
    throw new Error(
      'GOOGLE_PLACES_API_KEY is missing from the backend .env file.',
    );
  }

  return apiKey;
}

function normalizeText(value) {
  return String(value || '').trim();
}

function normalizeGoogleUri(uri) {
  const value = normalizeText(uri);

  if (!value) return null;
  if (value.startsWith('//')) return `https:${value}`;

  return value;
}

function buildSearchQuery({
  landmarkName,
  city = 'Jericho',
  country = 'Palestine',
}) {
  return [landmarkName, city, country]
    .map(normalizeText)
    .filter(Boolean)
    .join(', ');
}

function chooseBestPhoto(photos) {
  if (!Array.isArray(photos) || photos.length === 0) {
    return null;
  }

  const ranked = photos
    .filter((photo) => normalizeText(photo?.name))
    .map((photo) => {
      const width = Number(photo?.widthPx || 0);
      const height = Number(photo?.heightPx || 0);
      const ratio = height > 0 ? width / height : 0;

      // Prefer wide, high-resolution photos for the Then/Now slider.
      const landscapeBonus = ratio >= 1.25 ? 1_000_000 : 0;
      const resolutionScore = width * height;

      return {
        ...photo,
        _score: landscapeBonus + resolutionScore,
      };
    })
    .sort((a, b) => b._score - a._score);

  return ranked[0] || null;
}

function mapAttributions(authorAttributions) {
  if (!Array.isArray(authorAttributions)) {
    return [];
  }

  return authorAttributions.map((item) => ({
    displayName: normalizeText(item?.displayName) || 'Google Maps contributor',
    uri: normalizeGoogleUri(item?.uri),
    photoUri: normalizeGoogleUri(item?.photoUri),
  }));
}

async function parseGoogleError(response, fallbackMessage) {
  let details = '';

  try {
    const payload = await response.json();
    details =
      payload?.error?.message ||
      payload?.error?.status ||
      JSON.stringify(payload);
  } catch (_) {
    try {
      details = await response.text();
    } catch (_) {
      details = '';
    }
  }

  return new Error(
    `${fallbackMessage} (${response.status})${details ? `: ${details}` : ''}`,
  );
}

async function searchGooglePlace({
  landmarkName,
  city = 'Jericho',
  country = 'Palestine',
}) {
  const apiKey = requireApiKey();
  const cleanName = normalizeText(landmarkName);

  if (!cleanName) {
    throw new Error('landmarkName is required.');
  }

  const searchQuery = buildSearchQuery({
    landmarkName: cleanName,
    city,
    country,
  });

  const response = await fetch(GOOGLE_PLACES_SEARCH_URL, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Goog-Api-Key': apiKey,
      'X-Goog-FieldMask': [
        'places.id',
        'places.displayName',
        'places.formattedAddress',
        'places.googleMapsUri',
        'places.photos',
      ].join(','),
    },
    body: JSON.stringify({
      textQuery: searchQuery,
      pageSize: 5,
      languageCode: 'en',
      regionCode: 'PS',
      locationBias: {
        circle: {
          center: {
            latitude: 31.8611,
            longitude: 35.4607,
          },
          radius: 30000,
        },
      },
    }),
  });

  if (!response.ok) {
    throw await parseGoogleError(
      response,
      'Google Places search failed',
    );
  }

  const payload = await response.json();
  const places = Array.isArray(payload?.places)
    ? payload.places
    : [];

  if (places.length === 0) {
    throw new Error(
      `No Google Places result was found for "${searchQuery}".`,
    );
  }

  const placeWithPhoto =
    places.find(
      (place) =>
        Array.isArray(place?.photos) &&
        place.photos.length > 0,
    ) || places[0];

  const selectedPhoto = chooseBestPhoto(
    placeWithPhoto?.photos,
  );

  if (!selectedPhoto) {
    throw new Error(
      `Google Places found "${cleanName}", but it has no available photos.`,
    );
  }

  return {
    searchQuery,
    placeId: normalizeText(placeWithPhoto?.id),
    placeName:
      normalizeText(placeWithPhoto?.displayName?.text) ||
      cleanName,
    formattedAddress: normalizeText(
      placeWithPhoto?.formattedAddress,
    ),
    googleMapsUri:
      normalizeText(placeWithPhoto?.googleMapsUri) || null,
    photoName: normalizeText(selectedPhoto.name),
    widthPx: Number(selectedPhoto.widthPx || 0),
    heightPx: Number(selectedPhoto.heightPx || 0),
    authorAttributions: mapAttributions(
      selectedPhoto.authorAttributions,
    ),
  };
}

async function downloadGooglePlacePhoto({
  photoName,
  maxWidthPx = 1600,
  maxHeightPx = 1200,
}) {
  const apiKey = requireApiKey();
  const cleanPhotoName = normalizeText(photoName);

  if (!cleanPhotoName) {
    throw new Error('photoName is required.');
  }

  const width = Math.min(
    Math.max(Number(maxWidthPx) || 1600, 1),
    4800,
  );

  const height = Math.min(
    Math.max(Number(maxHeightPx) || 1200, 1),
    4800,
  );

  const mediaUrl = new URL(
    `https://places.googleapis.com/v1/${cleanPhotoName}/media`,
  );

  mediaUrl.searchParams.set('maxWidthPx', String(width));
  mediaUrl.searchParams.set('maxHeightPx', String(height));
  mediaUrl.searchParams.set('key', apiKey);

  const response = await fetch(mediaUrl, {
    method: 'GET',
    redirect: 'follow',
  });

  if (!response.ok) {
    throw await parseGoogleError(
      response,
      'Google Place photo download failed',
    );
  }

  const contentType =
    response.headers.get('content-type') ||
    'image/jpeg';

  if (!contentType.startsWith('image/')) {
    throw new Error(
      `Google returned an unexpected content type: ${contentType}`,
    );
  }

  const arrayBuffer = await response.arrayBuffer();

  return {
    buffer: Buffer.from(arrayBuffer),
    contentType,
  };
}

/**
 * Returns a real present-day place photo from Google Places.
 *
 * Important:
 * - Do not expose GOOGLE_PLACES_API_KEY to Flutter.
 * - Do not persist/re-upload Google photo bytes to Supabase Storage.
 * - Use the returned buffer from a backend route and include the returned
 *   author attribution wherever the image is displayed.
 */
async function getCurrentLandmarkPhoto({
  landmarkName,
  city = 'Jericho',
  country = 'Palestine',
  maxWidthPx = 1600,
  maxHeightPx = 1200,
}) {
  const place = await searchGooglePlace({
    landmarkName,
    city,
    country,
  });

  const photo = await downloadGooglePlacePhoto({
    photoName: place.photoName,
    maxWidthPx,
    maxHeightPx,
  });

  return {
    ...photo,
    source: 'google_places',
    place: {
      placeId: place.placeId,
      placeName: place.placeName,
      formattedAddress: place.formattedAddress,
      googleMapsUri: place.googleMapsUri,
      searchQuery: place.searchQuery,
      widthPx: place.widthPx,
      heightPx: place.heightPx,
      authorAttributions: place.authorAttributions,
    },
  };
}

module.exports = {
  searchGooglePlace,
  downloadGooglePlacePhoto,
  getCurrentLandmarkPhoto,
};
