const DURATION_HOURS = {
  two_hours: 2,
  half_day: 4,
  full_day: 8,
};

const DURATION_PRICES = {
  two_hours: 20,
  half_day: 35,
  full_day: 60,
};

function normalizeLanguages(value) {
  const source = Array.isArray(value) ? value : String(value || '').split(',');
  return [...new Set(source.map((item) => String(item).trim().toLowerCase()).filter(Boolean))];
}

function durationHours(durationType) {
  return DURATION_HOURS[durationType] || 0;
}

function calculatePrice(durationType) {
  return DURATION_PRICES[durationType] || null;
}

function timeToMinutes(value) {
  const parts = String(value || '').split(':');
  if (parts.length < 2) return null;
  const hours = Number(parts[0]);
  const minutes = Number(parts[1]);
  if (!Number.isInteger(hours) || !Number.isInteger(minutes)) return null;
  return hours * 60 + minutes;
}

function overlaps(startA, endA, startB, endB) {
  return startA < endB && startB < endA;
}

const TOUR_TIMEZONE = process.env.TOUR_TIMEZONE || 'Asia/Hebron';
const START_EARLY_MINUTES = 15;
const START_LATE_MINUTES = 30;

function getTimeZoneParts(date = new Date(), timeZone = TOUR_TIMEZONE) {
  const formatter = new Intl.DateTimeFormat('en-CA', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
  });

  const parts = Object.fromEntries(
    formatter
      .formatToParts(date)
      .filter((part) => part.type !== 'literal')
      .map((part) => [part.type, part.value])
  );

  return {
    date: `${parts.year}-${parts.month}-${parts.day}`,
    minutes: Number(parts.hour) * 60 + Number(parts.minute),
  };
}

function startTourEligibility(booking, now = new Date()) {
  if (!booking) {
    return { allowed: false, error: 'Booking not found.' };
  }

  const status = String(booking.booking_status || '').toLowerCase();
  if (status !== 'confirmed') {
    return {
      allowed: false,
      error: 'Only a confirmed booking can be started.',
    };
  }

  const bookingDate = String(booking.booking_date || '').split('T')[0];
  const bookingStart = timeToMinutes(booking.start_time);
  if (!bookingDate || bookingStart === null) {
    return { allowed: false, error: 'Booking date or start time is invalid.' };
  }

  const current = getTimeZoneParts(now);
  if (current.date !== bookingDate) {
    return {
      allowed: false,
      error: 'The tour can only be started on the booking date.',
    };
  }

  const windowStart = bookingStart - START_EARLY_MINUTES;
  const windowEnd = bookingStart + START_LATE_MINUTES;

  if (current.minutes < windowStart) {
    return {
      allowed: false,
      error: `The tour can be started only ${START_EARLY_MINUTES} minutes before its scheduled time.`,
    };
  }

  if (current.minutes > windowEnd) {
    return {
      allowed: false,
      error: `The allowed start window ended ${START_LATE_MINUTES} minutes after the scheduled time.`,
    };
  }

  return { allowed: true };
}

function bookingEndParts(booking) {
  const bookingDate = String(booking?.booking_date || '').split('T')[0];
  const startMinutes = timeToMinutes(booking?.start_time);
  const explicitEnd = timeToMinutes(booking?.end_time);
  const hours = durationHours(booking?.duration_type);

  if (!/^\d{4}-\d{2}-\d{2}$/.test(bookingDate)) return null;
  if (startMinutes === null) return null;

  const [year, month, day] = bookingDate.split('-').map(Number);
  const endMinutes = explicitEnd !== null ? explicitEnd : (hours ? startMinutes + hours * 60 : null);
  if (endMinutes === null) return null;
  const endDayOffset = Math.floor(endMinutes / (24 * 60));
  const normalizedEndMinutes = endMinutes % (24 * 60);
  const endDate = new Date(Date.UTC(year, month - 1, day + endDayOffset));

  return {
    dateString: endDate.toISOString().split('T')[0],
    minutes: normalizedEndMinutes,
  };
}

function shouldAutoCompleteBooking(booking, now = new Date()) {
  const status = String(booking?.booking_status || '').toLowerCase();

  if (!['confirmed', 'in_progress'].includes(status)) {
    return false;
  }

  const end = bookingEndParts(booking);
  if (!end) return false;

  const current = getTimeZoneParts(now);

  if (current.date > end.dateString) return true;
  if (current.date < end.dateString) return false;

  return current.minutes >= end.minutes;
}

async function finalizeExpiredBookings(db, filters = {}) {
  let query = db
    .from('guide_bookings')
    .select('id,visitor_id,guide_id,booking_date,start_time,end_time,duration_type,booking_status');

  if (filters.visitorId) {
    query = query.eq('visitor_id', filters.visitorId);
  }

  if (filters.guideId) {
    query = query.eq('guide_id', filters.guideId);
  }

  const { data: bookings, error: loadError } = await query;
  if (loadError) throw loadError;

  const expiredIds = (bookings || [])
    .filter((booking) => shouldAutoCompleteBooking(booking))
    .map((booking) => booking.id)
    .filter(Boolean);

  if (!expiredIds.length) {
    return { completedCount: 0 };
  }

  const nowIso = new Date().toISOString();

  const { error: updateError } = await db
    .from('guide_bookings')
    .update({
      booking_status: 'completed',
      updated_at: nowIso,
    })
    .in('id', expiredIds);

  if (updateError) throw updateError;

  await db
    .from('guide_live_locations')
    .update({
      is_sharing: false,
      updated_at: nowIso,
    })
    .in('booking_id', expiredIds);

  return { completedCount: expiredIds.length };
}

async function getGuideProfileByProfileId(db, profileId) {
  const { data, error } = await db
    .from('guide_profiles')
    .select('*')
    .eq('profile_id', profileId)
    .maybeSingle();
  if (error) throw error;
  return data || null;
}

async function applyAsGuide(db, profileId, body = {}) {
  const languages = normalizeLanguages(body.languages);
  if (!languages.length) return { error: 'At least one language is required.' };

  const yearsExperience = Math.max(0, Number.parseInt(body.years_experience, 10) || 0);
  const payload = {
    profile_id: profileId,
    bio: String(body.bio || '').trim() || null,
    languages,
    years_experience: yearsExperience,
    experience_years: yearsExperience,
    hourly_rate: Number(body.hourly_rate) > 0 ? Number(body.hourly_rate) : 20,
    is_available: body.is_available !== false,
    is_approved: false,
  };

  const existing = await getGuideProfileByProfileId(db, profileId);
  let result;
  if (existing) {
    result = await db
      .from('guide_profiles')
      .update(payload)
      .eq('id', existing.id)
      .select('*')
      .single();
  } else {
    result = await db.from('guide_profiles').insert(payload).select('*').single();
  }

  if (result.error) return { error: result.error.message };
  return { guideProfile: result.data };
}

async function setGuideAvailability(db, profileId, body = {}) {
  const guide = await getGuideProfileByProfileId(db, profileId);
  if (!guide) return { error: 'Guide profile not found.' };
  if (!guide.is_approved) return { error: 'Guide account is not approved yet.' };

  const availableDate = String(body.available_date || '').trim();
  const startTime = String(body.start_time || '').trim();
  const endTime = String(body.end_time || '').trim();
  const start = timeToMinutes(startTime);
  const end = timeToMinutes(endTime);

  if (!/^\d{4}-\d{2}-\d{2}$/.test(availableDate)) {
    return { error: 'available_date must use YYYY-MM-DD.' };
  }
  if (start === null || end === null || end <= start) {
    return { error: 'Invalid availability time range.' };
  }

  const { data, error } = await db
    .from('guide_availability')
    .insert({
      guide_id: guide.id,
      available_date: availableDate,
      start_time: startTime,
      end_time: endTime,
      is_booked: false,
    })
    .select('*')
    .single();

  if (error) return { error: error.message };
  return { availability: data };
}

async function listGuideAvailability(db, profileId) {
  const guide = await getGuideProfileByProfileId(db, profileId);
  if (!guide) return [];
  const { data, error } = await db
    .from('guide_availability')
    .select('*')
    .eq('guide_id', guide.id)
    .order('available_date', { ascending: true })
    .order('start_time', { ascending: true });
  if (error) throw error;
  return data || [];
}

async function deleteGuideAvailability(db, profileId, availabilityId) {
  const guide = await getGuideProfileByProfileId(db, profileId);
  if (!guide) return { error: 'Guide profile not found.' };
  const { error } = await db
    .from('guide_availability')
    .delete()
    .eq('id', availabilityId)
    .eq('guide_id', guide.id);
  if (error) return { error: error.message };
  return { ok: true };
}

async function listAvailableGuides(db, destinationSlug) {
  const { data, error } = await db
    .from('guide_profiles')
    .select(`
      id,
      profile_id,
      bio,
      languages,
      years_experience,
      experience_years,
      hourly_rate,
      rating,
      is_available,
      profiles:profile_id!inner(full_name,phone,avatar_url,city,country,destination_slug)
    `)
    .eq('is_approved', true)
    .eq('is_available', true)
    .eq('profiles.destination_slug', destinationSlug)
    .order('rating', { ascending: false })
    .order('experience_years', { ascending: false });

  if (error) throw error;

  return (data || []).map((guide) => {
    const applicationExperience =
      Number.parseInt(guide.experience_years, 10) || 0;
    const legacyExperience =
      Number.parseInt(guide.years_experience, 10) || 0;
    const normalizedExperience = Math.max(
      0,
      applicationExperience,
      legacyExperience
    );

    return {
      ...guide,
      years_experience: normalizedExperience,
      experience_years: normalizedExperience,
    };
  });
}

async function listPublicGuideAvailability(db, guideId, availableDate = null) {
  let query = db
    .from('guide_availability')
    .select('id,guide_id,available_date,start_time,end_time')
    .eq('guide_id', guideId)
    .eq('is_booked', false)
    .order('available_date', { ascending: true })
    .order('start_time', { ascending: true });

  if (availableDate) query = query.eq('available_date', availableDate);

  const { data: slots, error } = await query;
  if (error) throw error;

  if (!availableDate || !(slots || []).length) return slots || [];

  const { data: bookings, error: bookingsError } = await db
    .from('guide_bookings')
    .select('start_time,end_time,duration_type,booking_status')
    .eq('guide_id', guideId)
    .eq('booking_date', availableDate)
    .in('booking_status', ['confirmed', 'in_progress']);
  if (bookingsError) throw bookingsError;

  const { data: groupTours, error: groupToursError } = await db
    .from('guide_group_tours')
    .select('start_time,end_time,status')
    .eq('guide_id', guideId)
    .eq('tour_date', availableDate)
    .in('status', ['open', 'full', 'in_progress']);
  if (groupToursError) throw groupToursError;

  return (slots || []).map((slot) => ({
    ...slot,
    booked_ranges: [
      ...(bookings || []).map((booking) => {
      const start = timeToMinutes(booking.start_time);
      let end = timeToMinutes(booking.end_time);
      if (end === null && start !== null) {
        const hours = durationHours(booking.duration_type);
        end = hours ? start + hours * 60 : null;
      }
        return { start_time: booking.start_time, end_time: end === null ? null : `${String(Math.floor(end / 60)).padStart(2, '0')}:${String(end % 60).padStart(2, '0')}` };
      }),
      ...(groupTours || []).map((tour) => ({ start_time: tour.start_time, end_time: tour.end_time })),
    ].filter((range) => range.end_time),
  }));
}

async function createGuideBooking(db, visitorId, body = {}) {
  const guideId = String(body.guide_id || '').trim();
  const language = String(body.language || '').trim().toLowerCase();
  const bookingDate = String(body.booking_date || '').trim();
  const startTime = String(body.start_time || '').trim();
  const endTime = String(body.end_time || '').trim();
  const meetingPoint = String(body.meeting_point || '').trim() || null;
  const requestedStart = timeToMinutes(startTime);
  const requestedEnd = timeToMinutes(endTime);

  if (!guideId) return { error: 'guide_id is required.' };
  if (!language) return { error: 'language is required.' };
  if (!/^\d{4}-\d{2}-\d{2}$/.test(bookingDate)) return { error: 'booking_date must use YYYY-MM-DD.' };
  if (requestedStart === null || requestedEnd === null || requestedEnd <= requestedStart) {
    return { error: 'A valid start_time and end_time are required.' };
  }

  const { data: guide, error: guideError } = await db
    .from('guide_profiles')
   .select(
  'id,profile_id,languages,hourly_rate,is_approved,is_available'
)
    .eq('id', guideId)
    .maybeSingle();
  if (guideError) return { error: guideError.message };
  if (!guide || !guide.is_approved || !guide.is_available) return { error: 'The selected guide is not available.' };
  if (!normalizeLanguages(guide.languages).includes(language)) return { error: 'The selected guide does not support this language.' };

  const { data: slots, error: slotError } = await db
    .from('guide_availability')
    .select('id,start_time,end_time')
    .eq('guide_id', guideId)
    .eq('available_date', bookingDate)
    .eq('is_booked', false);
  if (slotError) return { error: slotError.message };

  const containingSlot = (slots || []).find((slot) => {
    const slotStart = timeToMinutes(slot.start_time);
    const slotEnd = timeToMinutes(slot.end_time);
    return slotStart !== null && slotEnd !== null && slotStart <= requestedStart && requestedEnd <= slotEnd;
  });
  if (!containingSlot) return { error: 'The selected time is outside this guide’s availability.', code: 'OUTSIDE_AVAILABILITY' };

  const { data: conflicts, error: conflictError } = await db
    .from('guide_bookings')
    .select('start_time,end_time,duration_type')
    .eq('guide_id', guideId)
    .eq('booking_date', bookingDate)
    .in('booking_status', ['confirmed', 'in_progress']);
  if (conflictError) return { error: conflictError.message };

  const hasConflict = (conflicts || []).some((booking) => {
    const bookedStart = timeToMinutes(booking.start_time);
    let bookedEnd = timeToMinutes(booking.end_time);
    if (bookedEnd === null && bookedStart !== null) {
      const hours = durationHours(booking.duration_type);
      bookedEnd = hours ? bookedStart + hours * 60 : null;
    }
    return bookedStart !== null && bookedEnd !== null && overlaps(requestedStart, requestedEnd, bookedStart, bookedEnd);
  });
  if (hasConflict) return { error: 'This guide has just been booked during the selected time. Choose another time.', code: 'TIME_CONFLICT' };

  const { data: groupConflicts, error: groupConflictError } = await db
    .from('guide_group_tours')
    .select('start_time,end_time')
    .eq('guide_id', guideId)
    .eq('tour_date', bookingDate)
    .in('status', ['open', 'full', 'in_progress']);
  if (groupConflictError) return { error: groupConflictError.message };
  const hasGroupConflict = (groupConflicts || []).some((tour) => {
    const groupStart = timeToMinutes(tour.start_time);
    const groupEnd = timeToMinutes(tour.end_time);
    return groupStart !== null && groupEnd !== null && overlaps(requestedStart, requestedEnd, groupStart, groupEnd);
  });
  if (hasGroupConflict) return { error: 'This guide has a group tour during the selected time.', code: 'TIME_CONFLICT' };

  const hours = (requestedEnd - requestedStart) / 60;
  const totalAmount = Number((hours * Number(guide.hourly_rate || 20)).toFixed(2));
  const durationType = hours === 2 ? 'two_hours' : hours === 4 ? 'half_day' : hours === 8 ? 'full_day' : 'custom';

  const { data, error } = await db.from('guide_bookings').insert({
    visitor_id: visitorId,
    guide_id: guideId,
    language,
    booking_date: bookingDate,
    start_time: startTime,
    end_time: endTime,
    duration_type: durationType,
    meeting_point: meetingPoint,
    total_amount: totalAmount,
    booking_status: 'confirmed',
    payment_status: 'pending',
    guide_confirmed_payment: false,
    notes: String(body.notes || '').trim() || null,
  }).select('*').single();

  if (error) return { error: error.message };
  return { booking: data, assignedGuide: guide, message: 'Guide booked successfully.' };
}

async function listVisitorBookings(db, visitorId) {
  await finalizeExpiredBookings(db, { visitorId });

  const { data, error } = await db
    .from('guide_bookings')
.select(`
  *,
  guide:guide_id(
    id,
    profile_id,
    bio,
    languages,
    years_experience,
    rating,
    profiles:profile_id(
      full_name,
      phone,
      avatar_url,
      city,
      country
    )
  )
`)    .eq('visitor_id', visitorId)
    .order('booking_date', { ascending: false });
  if (error) throw error;
  return data || [];
}

async function listAssignedBookings(db, profileId) {
  const guide = await getGuideProfileByProfileId(db, profileId);
  if (!guide) return [];

  await finalizeExpiredBookings(db, { guideId: guide.id });

  const { data, error } = await db
    .from('guide_bookings')
    .select('*,visitor:visitor_id(full_name,phone,email,avatar_url)')
    .eq('guide_id', guide.id)
    .order('booking_date', { ascending: true })
    .order('start_time', { ascending: true });
  if (error) throw error;
  return data || [];
}

async function updateBookingStatusByGuide(db, profileId, bookingId, status) {
  const allowed = new Set(['in_progress', 'completed']);
  if (!allowed.has(status)) return { error: 'Invalid guide booking status.' };

  const guide = await getGuideProfileByProfileId(db, profileId);
  if (!guide) return { error: 'Guide profile not found.' };

  const { data: booking, error: bookingError } = await db
    .from('guide_bookings')
    .select('id,guide_id,booking_date,start_time,booking_status')
    .eq('id', bookingId)
    .eq('guide_id', guide.id)
    .maybeSingle();

  if (bookingError) return { error: bookingError.message };
  if (!booking) return { error: 'Booking not found.' };

  const currentStatus = String(booking.booking_status || '').toLowerCase();

  if (status === 'in_progress') {
    const eligibility = startTourEligibility(booking);
    if (!eligibility.allowed) return { error: eligibility.error };

    const freshLocation = await getFreshBookingLocation(db, bookingId, 60);
    if (freshLocation.error) return { error: freshLocation.error };
  }

  if (status === 'completed') {
    if (currentStatus !== 'in_progress') {
      return { error: 'Only a tour in progress can be completed.' };
    }

    const nowIso = new Date().toISOString();

    const { data: completedBooking, error: completeError } = await db
      .from('guide_bookings')
      .update({
        booking_status: 'completed',
        updated_at: nowIso,
      })
      .eq('id', bookingId)
      .eq('guide_id', guide.id)
      .eq('booking_status', currentStatus)
      .select('*')
      .maybeSingle();

    if (completeError) return { error: completeError.message };
    if (!completedBooking) {
      return {
        error: 'The booking status changed. Refresh the dashboard and try again.',
      };
    }

    await db
      .from('guide_live_locations')
      .update({
        is_sharing: false,
        updated_at: nowIso,
      })
      .eq('booking_id', bookingId);

    return {
      booking: completedBooking,
      message: 'Tour completed. Waiting for visitor payment and rating.',
    };
  }

  const { data, error } = await db
    .from('guide_bookings')
    .update({
      booking_status: status,
      updated_at: new Date().toISOString(),
    })
    .eq('id', bookingId)
    .eq('guide_id', guide.id)
    .eq('booking_status', currentStatus)
    .select('*')
    .maybeSingle();

  if (error) return { error: error.message };
  if (!data) {
    return {
      error: 'The booking status changed. Refresh the dashboard and try again.',
    };
  }

  return { booking: data };
}


function validateCoordinates(latitude, longitude) {
  const lat = Number(latitude);
  const lng = Number(longitude);

  if (!Number.isFinite(lat) || lat < -90 || lat > 90) {
    return { error: 'latitude must be a number between -90 and 90.' };
  }

  if (!Number.isFinite(lng) || lng < -180 || lng > 180) {
    return { error: 'longitude must be a number between -180 and 180.' };
  }

  return { latitude: lat, longitude: lng };
}

async function shareVisitorLiveLocation(db, visitorId, body = {}) {
  const bookingId = String(body.booking_id || '').trim();
  if (!bookingId) return { error: 'booking_id is required.' };

  const coordinates = validateCoordinates(body.latitude, body.longitude);
  if (coordinates.error) return coordinates;

  const accuracyValue =
      body.accuracy_meters ?? body.accuracy ?? null;
  const accuracy =
      accuracyValue === null || accuracyValue === ''
          ? null
          : Number(accuracyValue);

  if (accuracy !== null && (!Number.isFinite(accuracy) || accuracy < 0)) {
    return { error: 'accuracy_meters must be zero or greater.' };
  }

  const { data: booking, error: bookingError } = await db
    .from('guide_bookings')
    .select('id,visitor_id,guide_id,booking_status')
    .eq('id', bookingId)
    .eq('visitor_id', visitorId)
    .maybeSingle();

  if (bookingError) return { error: bookingError.message };
  if (!booking) return { error: 'Booking not found or does not belong to this visitor.' };

  const status = String(booking.booking_status || '').toLowerCase();
  if (!['confirmed', 'in_progress'].includes(status)) {
    return {
      error: 'Location can only be shared for a confirmed or in-progress booking.',
    };
  }

  if (!booking.guide_id) {
    return { error: 'A guide has not been assigned to this booking yet.' };
  }

  const payload = {
    booking_id: bookingId,
    visitor_id: visitorId,
    latitude: coordinates.latitude,
    longitude: coordinates.longitude,
    accuracy_meters: accuracy,
    is_sharing: true,
    updated_at: new Date().toISOString(),
  };

  const { data, error } = await db
    .from('guide_live_locations')
    .upsert(payload, { onConflict: 'booking_id' })
    .select('*')
    .single();

  if (error) return { error: error.message };
  return { location: data };
}

async function stopVisitorLiveLocation(db, visitorId, bookingId) {
  const normalizedBookingId = String(bookingId || '').trim();
  if (!normalizedBookingId) return { error: 'booking_id is required.' };

  const { data: booking, error: bookingError } = await db
    .from('guide_bookings')
    .select('id')
    .eq('id', normalizedBookingId)
    .eq('visitor_id', visitorId)
    .maybeSingle();

  if (bookingError) return { error: bookingError.message };
  if (!booking) return { error: 'Booking not found or does not belong to this visitor.' };

  const { data, error } = await db
    .from('guide_live_locations')
    .update({
      is_sharing: false,
      updated_at: new Date().toISOString(),
    })
    .eq('booking_id', normalizedBookingId)
    .eq('visitor_id', visitorId)
    .select('*')
    .maybeSingle();

  if (error) return { error: error.message };

  return {
    ok: true,
    location: data || null,
    message: data
        ? 'Location sharing stopped.'
        : 'No active location record was found.',
  };
}

async function getAssignedVisitorLiveLocation(db, guideProfileId, bookingId) {
  const normalizedBookingId = String(bookingId || '').trim();
  if (!normalizedBookingId) return { error: 'booking_id is required.' };

  const guide = await getGuideProfileByProfileId(db, guideProfileId);
  if (!guide) return { error: 'Guide profile not found.' };

  const { data: booking, error: bookingError } = await db
    .from('guide_bookings')
    .select('id,visitor_id,guide_id,booking_status')
    .eq('id', normalizedBookingId)
    .eq('guide_id', guide.id)
    .maybeSingle();

  if (bookingError) return { error: bookingError.message };
  if (!booking) return { error: 'Booking not found or is not assigned to this guide.' };

  const { data, error } = await db
    .from('guide_live_locations')
    .select('*')
    .eq('booking_id', normalizedBookingId)
    .eq('visitor_id', booking.visitor_id)
    .eq('is_sharing', true)
    .maybeSingle();

  if (error) return { error: error.message };

  if (!data) {
    return {
      location: null,
      message: 'The visitor is not currently sharing a location.',
    };
  }

  const updatedAt = new Date(data.updated_at);
  const ageSeconds = Number.isNaN(updatedAt.getTime())
    ? null
    : Math.max(0, Math.floor((Date.now() - updatedAt.getTime()) / 1000));

  return {
    location: {
      ...data,
      age_seconds: ageSeconds,
      is_stale: ageSeconds === null || ageSeconds > 60,
    },
  };
}

async function getFreshBookingLocation(db, bookingId, maxAgeSeconds = 60) {
  const { data, error } = await db
    .from('guide_live_locations')
    .select('id,is_sharing,updated_at')
    .eq('booking_id', bookingId)
    .eq('is_sharing', true)
    .maybeSingle();

  if (error) return { error: error.message };
  if (!data) return { error: 'Waiting for the visitor to share their location.' };

  const updatedAt = new Date(data.updated_at);
  if (Number.isNaN(updatedAt.getTime())) {
    return { error: 'The visitor location timestamp is invalid.' };
  }

  const ageSeconds = Math.floor((Date.now() - updatedAt.getTime()) / 1000);
  if (ageSeconds > maxAgeSeconds) {
    return {
      error: 'The visitor location is outdated. Ask the visitor to keep location sharing active.',
    };
  }

  return { location: data };
}


async function getVisitorBookingForAction(db, visitorId, bookingId) {
  const { data, error } = await db
    .from('guide_bookings')
    .select('id,visitor_id,guide_id,booking_status,payment_status,guide_confirmed_payment,visitor_rating')
    .eq('id', bookingId)
    .eq('visitor_id', visitorId)
    .maybeSingle();

  if (error) return { error: error.message };
  if (!data) return { error: 'Booking not found or does not belong to this visitor.' };

  return { booking: data };
}

async function finalizeBookingWhenReady(db, bookingId) {
  const { data: booking, error } = await db
    .from('guide_bookings')
    .select('id,guide_id,total_amount,booking_status,payment_status,guide_confirmed_payment,visitor_rating')
    .eq('id', bookingId)
    .maybeSingle();
  if (error) return { error: error.message };
  if (!booking) return { finalized: true, deleted: true };

  const ready = String(booking.booking_status).toLowerCase() === 'completed' &&
    String(booking.payment_status).toLowerCase() === 'paid' &&
    booking.guide_confirmed_payment === true &&
    Number(booking.visitor_rating) >= 1;
  if (!ready) return { finalized: false, booking };

  const { data: guide } = await db
    .from('guide_profiles')
    .select('rating,rating_count,total_earnings')
    .eq('id', booking.guide_id)
    .maybeSingle();

  if (guide) {
    const oldCount = Number(guide.rating_count || 0);
    const oldRating = Number(guide.rating || 0);
    const rating = Number(booking.visitor_rating);
    const newCount = oldCount + 1;
    const newRating = Number(((oldRating * oldCount + rating) / newCount).toFixed(2));
    const newEarnings = Number((Number(guide.total_earnings || 0) + Number(booking.total_amount || 0)).toFixed(2));

    const { error: guideUpdateError } = await db
      .from('guide_profiles')
      .update({ rating: newRating, rating_count: newCount, total_earnings: newEarnings })
      .eq('id', booking.guide_id);
    if (guideUpdateError) return { error: guideUpdateError.message };
  }

  await db.from('guide_live_locations').delete().eq('booking_id', bookingId);
  const { error: deleteError } = await db.from('guide_bookings').delete().eq('id', bookingId);
  if (deleteError) return { error: deleteError.message };
  return { finalized: true, deleted: true, message: 'Payment and rating completed. Booking removed.' };
}

async function confirmBookingPaymentByGuide(db, profileId, bookingId) {
  const guide = await getGuideProfileByProfileId(db, profileId);
  if (!guide) return { error: 'Guide profile not found.' };

  const { data: booking, error } = await db
    .from('guide_bookings')
    .select('*')
    .eq('id', bookingId)
    .eq('guide_id', guide.id)
    .maybeSingle();
  if (error) return { error: error.message };
  if (!booking) return { error: 'Booking not found.' };
  if (String(booking.booking_status).toLowerCase() !== 'completed') return { error: 'Payment can only be confirmed after the tour is completed.' };

  const nowIso = new Date().toISOString();
  const { data, error: updateError } = await db
    .from('guide_bookings')
    .update({ payment_status: 'paid', guide_confirmed_payment: true, paid_at: nowIso, updated_at: nowIso })
    .eq('id', bookingId)
    .eq('guide_id', guide.id)
    .select('*')
    .maybeSingle();
  if (updateError) return { error: updateError.message };

  const finalization = await finalizeBookingWhenReady(db, bookingId);
  if (finalization.error) return finalization;
  return { booking: finalization.deleted ? null : data, ...finalization, message: finalization.deleted ? finalization.message : 'Payment confirmed. Waiting for the visitor rating.' };
}

async function rateCompletedGuideBooking(db, visitorId, bookingId, ratingValue) {
  const rating = Number.parseInt(ratingValue, 10);
  if (!Number.isInteger(rating) || rating < 1 || rating > 5) return { error: 'rating must be an integer from 1 to 5.' };

  const lookup = await getVisitorBookingForAction(db, visitorId, bookingId);
  if (lookup.error) return lookup;
  if (String(lookup.booking.booking_status).toLowerCase() !== 'completed') return { error: 'The guide can be rated after the tour is completed.' };

  const nowIso = new Date().toISOString();
  const { data, error } = await db
    .from('guide_bookings')
    .update({ visitor_rating: rating, rated_at: nowIso, updated_at: nowIso })
    .eq('id', bookingId)
    .eq('visitor_id', visitorId)
    .select('*')
    .maybeSingle();
  if (error) return { error: error.message };

  const finalization = await finalizeBookingWhenReady(db, bookingId);
  if (finalization.error) return finalization;
  return { booking: finalization.deleted ? null : data, ...finalization, message: finalization.deleted ? finalization.message : 'Rating saved. Waiting for the guide to confirm payment.' };
}

async function listGuidesForAdmin(db, status = null) {
  let query = db
    .from('guide_profiles')
    .select(`
      *,
      profiles:profile_id(
        id,
        full_name,
        email,
        phone,
        avatar_url,
        role
      )
    `)
    .order('created_at', { ascending: false });

  if (
    status &&
    ['pending', 'approved', 'rejected'].includes(status)
  ) {
    query = query.eq('application_status', status);
  }

  const { data, error } = await query;

  if (error) throw error;
  return data || [];
}

async function getGuidePlansForAdmin(db, guideId) {
  const { data: guide, error: guideError } = await db
    .from('guide_profiles')
    .select(`
      *,
      profiles:profile_id(
        id,
        full_name,
        email,
        phone,
        avatar_url,
        role
      )
    `)
    .eq('id', guideId)
    .maybeSingle();

  if (guideError) throw guideError;
  if (!guide) return null;

  const [individualResult, groupResult] = await Promise.all([
    db
      .from('guide_bookings')
      .select(`
        id,
        booking_date,
        start_time,
        end_time,
        duration_type,
        language,
        meeting_point,
        notes,
        total_amount,
        booking_status,
        guide_confirmed_payment,
        visitor_rating,
        created_at,
        visitor:visitor_id(
          id,
          full_name,
          email,
          phone,
          avatar_url
        )
      `)
      .eq('guide_id', guideId)
      .order('booking_date', { ascending: false })
      .order('start_time', { ascending: false }),
    db
      .from('guide_group_tours')
      .select(`
        *,
        members:guide_group_tour_members(
          id,
          visitor_id,
          payment_status,
          status,
          visitor_rating,
          joined_at,
          visitor:visitor_id(
            id,
            full_name,
            email,
            phone,
            avatar_url
          )
        )
      `)
      .eq('guide_id', guideId)
      .order('tour_date', { ascending: false })
      .order('start_time', { ascending: false }),
  ]);

  if (individualResult.error) throw individualResult.error;
  if (groupResult.error) throw groupResult.error;

  return {
    guide,
    individualBookings: individualResult.data || [],
    groupTours: (groupResult.data || []).map(normalizeGroupTour),
  };
}

async function approveGuide(db, guideId) {
  const { data: guide, error: guideError } = await db
    .from('guide_profiles')
.update({
  is_approved: true,
  is_available: true,
  application_status: 'approved',
  reviewed_at: new Date().toISOString(),
})    .eq('id', guideId)
    .select('*')
    .maybeSingle();
  if (guideError) return { error: guideError.message };
  if (!guide) return { error: 'Guide not found.' };

  const { error: roleError } = await db
    .from('profiles')
    .update({ role: 'guide' })
    .eq('id', guide.profile_id);
  if (roleError) return { error: roleError.message };
  return { guide };
}

async function rejectGuide(db, guideId) {
  const { data, error } = await db
    .from('guide_profiles')
.update({
  is_approved: false,
  is_available: false,
  application_status: 'rejected',
  reviewed_at: new Date().toISOString(),
})    .eq('id', guideId)
    .select('*')
    .maybeSingle();
  if (error) return { error: error.message };
  if (!data) return { error: 'Guide not found.' };
  return { guide: data };
}

async function listBookingsForAdmin(db) {
  const { data, error } = await db
    .from('guide_bookings')
    .select('*,visitor:visitor_id(id,full_name,email,phone),guide:guide_id(id,profile_id,profiles:profile_id(full_name,email,phone))')
    .order('booking_date', { ascending: false });
  if (error) throw error;
  return data || [];
}

async function assignGuideByAdmin(db, bookingId, guideId) {
  const { data: guide, error: guideError } = await db
    .from('guide_profiles')
    .select('id,is_approved,is_available')
    .eq('id', guideId)
    .maybeSingle();
  if (guideError) return { error: guideError.message };
  if (!guide || !guide.is_approved || !guide.is_available) {
    return { error: 'Guide is not approved or available.' };
  }

  const { data, error } = await db
    .from('guide_bookings')
    .update({ guide_id: guideId, booking_status: 'confirmed', updated_at: new Date().toISOString() })
    .eq('id', bookingId)
    .select('*')
    .maybeSingle();
  if (error) return { error: error.message };
  if (!data) return { error: 'Booking not found.' };
  return { booking: data };
}

function normalizeGroupTour(row) {
  const members = Array.isArray(row?.members)
      ? row.members
      : [];

  return {
    ...row,
    members,
    participant_count: members.length,
    remaining_seats: Math.max(
      0,
      Number(row?.max_participants || 5) - members.length
    ),
  };
}

async function guideHasTimeConflict(db, guideId, tourDate, startTime, endTime, excludeGroupTourId = null) {
  const requestedStart = timeToMinutes(startTime);
  const requestedEnd = timeToMinutes(endTime);
  if (requestedStart === null || requestedEnd === null) return true;

  const { data: individual, error: individualError } = await db
    .from('guide_bookings')
    .select('start_time,end_time,duration_type')
    .eq('guide_id', guideId)
    .eq('booking_date', tourDate)
    .in('booking_status', ['confirmed', 'in_progress']);
  if (individualError) throw individualError;

  const individualConflict = (individual || []).some((booking) => {
    const start = timeToMinutes(booking.start_time);
    let end = timeToMinutes(booking.end_time);
    if (end === null && start !== null) {
      const hours = durationHours(booking.duration_type);
      end = hours ? start + hours * 60 : null;
    }
    return start !== null && end !== null && overlaps(requestedStart, requestedEnd, start, end);
  });
  if (individualConflict) return true;

  let groupQuery = db
    .from('guide_group_tours')
    .select('id,start_time,end_time')
    .eq('guide_id', guideId)
    .eq('tour_date', tourDate)
    .in('status', ['open', 'full', 'in_progress']);
  if (excludeGroupTourId) groupQuery = groupQuery.neq('id', excludeGroupTourId);
  const { data: groups, error: groupError } = await groupQuery;
  if (groupError) throw groupError;

  return (groups || []).some((tour) => {
    const start = timeToMinutes(tour.start_time);
    const end = timeToMinutes(tour.end_time);
    return start !== null && end !== null && overlaps(requestedStart, requestedEnd, start, end);
  });
}

async function createGroupTour(db, profileId, body = {}) {
  const guide = await getGuideProfileByProfileId(db, profileId);
  if (!guide) return { error: 'Guide profile not found.' };
  if (!guide.is_approved) return { error: 'Guide account is not approved yet.' };

  const title = String(body.title || '').trim();
  const description = String(body.description || '').trim() || null;
  const plan = Array.isArray(body.plan)
    ? body.plan.map((item) => String(item).trim()).filter(Boolean)
    : String(body.plan || '').split(',').map((item) => item.trim()).filter(Boolean);
  const tourDate = String(body.tour_date || '').trim();
  const startTime = String(body.start_time || '').trim();
  const endTime = String(body.end_time || '').trim();
  const meetingPoint = String(body.meeting_point || '').trim();
  const language = String(body.language || '').trim().toLowerCase();
  const pricePerPerson = Number(body.price_per_person);
  const maxParticipants = Number.parseInt(body.max_participants, 10) || 5;

  if (!title) return { error: 'title is required.' };
  if (!/^\d{4}-\d{2}-\d{2}$/.test(tourDate)) return { error: 'tour_date must use YYYY-MM-DD.' };
  const start = timeToMinutes(startTime);
  const end = timeToMinutes(endTime);
  if (start === null || end === null || end <= start) return { error: 'A valid start_time and end_time are required.' };
  if (!meetingPoint) return { error: 'meeting_point is required.' };
  if (!language) return { error: 'language is required.' };
  if (!Number.isFinite(pricePerPerson) || pricePerPerson < 0) return { error: 'price_per_person must be zero or greater.' };
  if (maxParticipants < 2 || maxParticipants > 5) return { error: 'max_participants must be between 2 and 5.' };

  const { data: availability, error: availabilityError } = await db
    .from('guide_availability')
    .select('start_time,end_time')
    .eq('guide_id', guide.id)
    .eq('available_date', tourDate)
    .eq('is_booked', false);
  if (availabilityError) return { error: availabilityError.message };
  const insideAvailability = (availability || []).some((slot) => {
    const slotStart = timeToMinutes(slot.start_time);
    const slotEnd = timeToMinutes(slot.end_time);
    return slotStart !== null && slotEnd !== null && slotStart <= start && end <= slotEnd;
  });
  if (!insideAvailability) return { error: 'The group tour must be inside one of your available time slots.' };

  if (await guideHasTimeConflict(db, guide.id, tourDate, startTime, endTime)) {
    return { error: 'This time overlaps another individual or group tour.', code: 'TIME_CONFLICT' };
  }

  const { data, error } = await db
    .from('guide_group_tours')
    .insert({
      guide_id: guide.id,
      title,
      description,
      plan,
      tour_date: tourDate,
      start_time: startTime,
      end_time: endTime,
      meeting_point: meetingPoint,
      language,
      price_per_person: pricePerPerson,
      max_participants: maxParticipants,
      status: 'open',
    })
    .select('*')
    .single();
  if (error) return { error: error.message };
  return { groupTour: normalizeGroupTour(data), message: 'Group tour created successfully.' };
}


async function permanentlyDeleteEndedGroupTours(db, { guideId = null, visitorId = null } = {}) {
  const now = getTimeZoneParts();

  let query = db
    .from('guide_group_tours')
    .select('id,guide_id,tour_date,end_time,status');

  if (guideId) query = query.eq('guide_id', guideId);

  const { data: tours, error: toursError } = await query;
  if (toursError) throw toursError;

  let allowedTourIds = null;
  if (visitorId) {
    const { data: memberships, error: membershipError } = await db
      .from('guide_group_tour_members')
      .select('group_tour_id')
      .eq('visitor_id', visitorId);
    if (membershipError) throw membershipError;
    allowedTourIds = new Set((memberships || []).map((row) => row.group_tour_id).filter(Boolean));
  }

  const endedIds = (tours || [])
    .filter((tour) => {
      if (allowedTourIds && !allowedTourIds.has(tour.id)) return false;

      const date = String(tour.tour_date || '').split('T')[0];
      if (!date) return false;

      if (date < now.date) return true;
      if (date > now.date) return false;

      const endMinutes = timeToMinutes(tour.end_time);
      return endMinutes !== null && endMinutes <= now.minutes;
    })
    .map((tour) => tour.id)
    .filter(Boolean);

  if (!endedIds.length) return { deletedCount: 0 };

  const { error: locationError } = await db
    .from('guide_group_live_locations')
    .delete()
    .in('group_tour_id', endedIds);
  if (locationError) throw locationError;

  const { error: memberError } = await db
    .from('guide_group_tour_members')
    .delete()
    .in('group_tour_id', endedIds);
  if (memberError) throw memberError;

  const { data: deleted, error: deleteError } = await db
    .from('guide_group_tours')
    .delete()
    .in('id', endedIds)
    .select('id');
  if (deleteError) throw deleteError;

  console.log('Permanently deleted ended group tours:', (deleted || []).map((row) => row.id));
  return { deletedCount: (deleted || []).length };
}

async function listGuideGroupTours(db, profileId) {
  const guide = await getGuideProfileByProfileId(db, profileId);
  if (!guide) return [];

  await permanentlyDeleteEndedGroupTours(db, { guideId: guide.id });

  const { data, error } = await db
    .from('guide_group_tours')
    .select(`*,members:guide_group_tour_members(*,visitor:visitor_id(full_name,email,phone,avatar_url))`)
    .eq('guide_id', guide.id)
    .order('tour_date', { ascending: true })
    .order('start_time', { ascending: true });
  if (error) throw error;
  return (data || []).map(normalizeGroupTour);
}

async function listPublicGroupTours(db, guideId) {
  await permanentlyDeleteEndedGroupTours(db, { guideId });

  const now = getTimeZoneParts();
  const { data, error } = await db
    .from('guide_group_tours')
    .select(`
      *,
      guide:guide_id(
        id,
        rating,
        profiles:profile_id(full_name,phone,avatar_url)
      ),
      members:guide_group_tour_members(
        id,visitor_id,payment_status,visitor_rating,joined_at
      )
    `)
    .eq('guide_id', guideId)
    .gte('tour_date', now.date)
    .in('status', ['open', 'full'])
    .order('tour_date', { ascending: true })
    .order('start_time', { ascending: true });
  if (error) throw error;
  return (data || []).map(normalizeGroupTour);
}

async function joinGroupTour(db, visitorId, groupTourId) {
  const { data: tour, error: tourError } = await db
    .from('guide_group_tours')
    .select('*,members:guide_group_tour_members(id,visitor_id,status)')
    .eq('id', groupTourId)
    .maybeSingle();
  if (tourError) return { error: tourError.message };
  if (!tour) return { error: 'Group tour not found.' };
  if (String(tour.status) !== 'open') return { error: 'This group tour is not open for booking.' };

  const normalized = normalizeGroupTour(tour);
  if (normalized.participant_count >= Number(tour.max_participants || 5)) {
    await db.from('guide_group_tours').update({ status: 'full' }).eq('id', tour.id);
    return { error: 'This group tour is full.' };
  }
  if (normalized.members.some((member) => member.visitor_id === visitorId)) {
    return { error: 'You already joined this group tour.' };
  }

  const { data: individual, error: individualError } = await db
    .from('guide_bookings')
    .select('start_time,end_time,duration_type')
    .eq('visitor_id', visitorId)
    .eq('booking_date', tour.tour_date)
    .in('booking_status', ['confirmed', 'in_progress']);
  if (individualError) return { error: individualError.message };
  const ts = timeToMinutes(tour.start_time);
  const te = timeToMinutes(tour.end_time);
  const visitorConflict = (individual || []).some((booking) => {
    const bs = timeToMinutes(booking.start_time);
    let be = timeToMinutes(booking.end_time);
    if (be === null && bs !== null) {
      const hours = durationHours(booking.duration_type);
      be = hours ? bs + hours * 60 : null;
    }
    return ts !== null && te !== null && bs !== null && be !== null && overlaps(ts, te, bs, be);
  });
  if (visitorConflict) return { error: 'You already have another guide booking during this time.' };

  const { data: membership, error } = await db
    .from('guide_group_tour_members')
    .insert({ group_tour_id: tour.id, visitor_id: visitorId, payment_status: 'pending', status: 'confirmed' })
    .select('*')
    .single();
  if (error) return { error: error.message };

  const newCount = normalized.participant_count + 1;
  if (newCount >= Number(tour.max_participants || 5)) {
    await db.from('guide_group_tours').update({ status: 'full' }).eq('id', tour.id);
  }
  return { membership, message: 'You joined the group tour successfully.' };
}

function jerichoNowParts() {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Jerusalem',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
    hourCycle: 'h23',
  }).formatToParts(new Date());

  const values = Object.fromEntries(
    parts.filter((part) => part.type !== 'literal').map((part) => [part.type, part.value])
  );

  return {
    date: `${values.year}-${values.month}-${values.day}`,
    minutes: Number(values.hour) * 60 + Number(values.minute),
  };
}

function visitorGroupTourIsVisible(membership, now) {
  const tour = membership?.group_tour;
  if (!tour) return false;

  const status = String(tour.status || '').toLowerCase();

  if (['cancelled', 'expired'].includes(status)) return false;

  // A completed tour must stay visible to this visitor until both
  // the visitor rating and guide payment confirmation are finished.
  if (status === 'completed') {
    const paid = String(membership.payment_status || '').toLowerCase() === 'paid';
    const rated = Number(membership.visitor_rating) >= 1;
    return !(paid && rated);
  }

  const tourDate = String(tour.tour_date || '').split('T')[0];
  if (!tourDate) return false;
  if (tourDate < now.date) return false;
  if (tourDate > now.date) return true;

  const endMinutes = timeToMinutes(tour.end_time);
  return endMinutes === null || endMinutes > now.minutes;
}

async function listVisitorGroupTours(db, visitorId) {
  await permanentlyDeleteEndedGroupTours(db, { visitorId });

  const { data, error } = await db
    .from('guide_group_tour_members')
    .select(`*,group_tour:group_tour_id(*,guide:guide_id(id,rating,profiles:profile_id(full_name,phone,avatar_url)))`)
    .eq('visitor_id', visitorId)
    .neq('status', 'cancelled')
    .order('joined_at', { ascending: false });
  if (error) throw error;
  return data || [];
}

async function updateGroupTourStatus(db, profileId, groupTourId, status) {
  if (!['in_progress', 'completed', 'cancelled'].includes(status)) return { error: 'Invalid group tour status.' };
  const guide = await getGuideProfileByProfileId(db, profileId);
  if (!guide) return { error: 'Guide profile not found.' };
  const { data, error } = await db
    .from('guide_group_tours')
    .update({ status, updated_at: new Date().toISOString() })
    .eq('id', groupTourId)
    .eq('guide_id', guide.id)
    .select('*')
    .maybeSingle();
  if (error) return { error: error.message };
  if (!data) return { error: 'Group tour not found.' };
  return { groupTour: data };
}


async function shareGroupTourLiveLocation(
  db,
  visitorId,
  groupTourId,
  body = {}
) {
  const normalizedTourId = String(groupTourId || '').trim();
  if (!normalizedTourId) return { error: 'group_tour_id is required.' };

  const coordinates = validateCoordinates(body.latitude, body.longitude);
  if (coordinates.error) return coordinates;

  const accuracyValue =
    body.accuracy_meters ?? body.accuracy ?? null;
  const accuracy =
    accuracyValue === null || accuracyValue === ''
      ? null
      : Number(accuracyValue);

  if (accuracy !== null && (!Number.isFinite(accuracy) || accuracy < 0)) {
    return { error: 'accuracy_meters must be zero or greater.' };
  }

  const { data: tour, error: tourError } = await db
    .from('guide_group_tours')
    .select('id,status')
    .eq('id', normalizedTourId)
    .maybeSingle();

  if (tourError) return { error: tourError.message };
  if (!tour) return { error: 'Group tour not found.' };

  const tourStatus = String(tour.status || '').toLowerCase();
  if (!['open', 'full', 'in_progress'].includes(tourStatus)) {
    return {
      error:
        'Location can only be shared for an active group tour.',
    };
  }

  const { data: membership, error: membershipError } = await db
    .from('guide_group_tour_members')
    .select('id,group_tour_id,visitor_id,status')
    .eq('group_tour_id', normalizedTourId)
    .eq('visitor_id', visitorId)
    .neq('status', 'cancelled')
    .maybeSingle();

  if (membershipError) return { error: membershipError.message };
  if (!membership) {
    return {
      error:
        'You are not an active participant in this group tour.',
    };
  }

  const payload = {
    group_tour_id: normalizedTourId,
    member_id: membership.id,
    visitor_id: visitorId,
    latitude: coordinates.latitude,
    longitude: coordinates.longitude,
    accuracy_meters: accuracy,
    is_sharing: true,
    updated_at: new Date().toISOString(),
  };

  const { data, error } = await db
    .from('guide_group_live_locations')
    .upsert(payload, { onConflict: 'member_id' })
    .select('*')
    .single();

  if (error) return { error: error.message };

  return {
    location: data,
    message: 'Group-tour live location updated.',
  };
}

async function stopGroupTourLiveLocation(
  db,
  visitorId,
  groupTourId
) {
  const normalizedTourId = String(groupTourId || '').trim();
  if (!normalizedTourId) return { error: 'group_tour_id is required.' };

  const { data: membership, error: membershipError } = await db
    .from('guide_group_tour_members')
    .select('id')
    .eq('group_tour_id', normalizedTourId)
    .eq('visitor_id', visitorId)
    .neq('status', 'cancelled')
    .maybeSingle();

  if (membershipError) return { error: membershipError.message };
  if (!membership) {
    return {
      error:
        'You are not an active participant in this group tour.',
    };
  }

  const { data, error } = await db
    .from('guide_group_live_locations')
    .update({
      is_sharing: false,
      updated_at: new Date().toISOString(),
    })
    .eq('member_id', membership.id)
    .eq('visitor_id', visitorId)
    .select('*')
    .maybeSingle();

  if (error) return { error: error.message };

  return {
    ok: true,
    location: data || null,
    message: data
      ? 'Group-tour location sharing stopped.'
      : 'No active group-tour location record was found.',
  };
}

async function getGroupMemberLiveLocation(
  db,
  profileId,
  groupTourId,
  memberId
) {
  const normalizedTourId = String(groupTourId || '').trim();
  const normalizedMemberId = String(memberId || '').trim();

  if (!normalizedTourId) return { error: 'group_tour_id is required.' };
  if (!normalizedMemberId) return { error: 'member_id is required.' };

  const guide = await getGuideProfileByProfileId(db, profileId);
  if (!guide) return { error: 'Guide profile not found.' };

  const { data: tour, error: tourError } = await db
    .from('guide_group_tours')
    .select('id,guide_id')
    .eq('id', normalizedTourId)
    .eq('guide_id', guide.id)
    .maybeSingle();

  if (tourError) return { error: tourError.message };
  if (!tour) {
    return {
      error:
        'Group tour not found or does not belong to this guide.',
    };
  }

  const { data: membership, error: membershipError } = await db
    .from('guide_group_tour_members')
    .select('id,visitor_id,status')
    .eq('id', normalizedMemberId)
    .eq('group_tour_id', normalizedTourId)
    .maybeSingle();

  if (membershipError) return { error: membershipError.message };
  if (!membership) return { error: 'Participant not found.' };

  const { data, error } = await db
    .from('guide_group_live_locations')
    .select('*')
    .eq('member_id', membership.id)
    .eq('group_tour_id', normalizedTourId)
    .eq('visitor_id', membership.visitor_id)
    .eq('is_sharing', true)
    .maybeSingle();

  if (error) return { error: error.message };

  if (!data) {
    return {
      location: null,
      message:
        'This participant is not currently sharing a location.',
    };
  }

  const updatedAt = new Date(data.updated_at);
  const ageSeconds = Number.isNaN(updatedAt.getTime())
    ? null
    : Math.max(
        0,
        Math.floor((Date.now() - updatedAt.getTime()) / 1000)
      );

  return {
    location: {
      ...data,
      age_seconds: ageSeconds,
      is_stale: ageSeconds === null || ageSeconds > 60,
    },
  };
}


async function finalizeGroupMemberWhenReady(db, groupTourId, memberId) {
  const { data: member, error: memberError } = await db
    .from('guide_group_tour_members')
    .select('id,group_tour_id,visitor_id,payment_status,visitor_rating')
    .eq('id', memberId)
    .eq('group_tour_id', groupTourId)
    .maybeSingle();

  if (memberError) return { error: memberError.message };
  if (!member) return { finalized: true, deleted: true };

  const ready =
    String(member.payment_status || '').toLowerCase() === 'paid' &&
    Number(member.visitor_rating) >= 1;

  if (!ready) return { finalized: false, member };

  const { data: tour, error: tourError } = await db
    .from('guide_group_tours')
    .select('id,guide_id,price_per_person,status')
    .eq('id', groupTourId)
    .maybeSingle();

  if (tourError) return { error: tourError.message };
  if (!tour) return { error: 'Group tour not found.' };
  if (String(tour.status || '').toLowerCase() !== 'completed') {
    return { error: 'The group tour must be completed first.' };
  }

  const { data: guide, error: guideError } = await db
    .from('guide_profiles')
    .select('rating,rating_count,total_earnings')
    .eq('id', tour.guide_id)
    .maybeSingle();

  if (guideError) return { error: guideError.message };

  if (guide) {
    const oldCount = Number(guide.rating_count || 0);
    const oldRating = Number(guide.rating || 0);
    const rating = Number(member.visitor_rating);
    const newCount = oldCount + 1;
    const newRating = Number(
      ((oldRating * oldCount + rating) / newCount).toFixed(2)
    );
    const newEarnings = Number(
      (
        Number(guide.total_earnings || 0) +
        Number(tour.price_per_person || 0)
      ).toFixed(2)
    );

    const { error: updateGuideError } = await db
      .from('guide_profiles')
      .update({
        rating: newRating,
        rating_count: newCount,
        total_earnings: newEarnings,
      })
      .eq('id', tour.guide_id);

    if (updateGuideError) return { error: updateGuideError.message };
  }

  await db
    .from('guide_group_live_locations')
    .delete()
    .eq('member_id', memberId);

  const { error: deleteError } = await db
    .from('guide_group_tour_members')
    .delete()
    .eq('id', memberId)
    .eq('group_tour_id', groupTourId);

  if (deleteError) return { error: deleteError.message };

  const { count: remainingMembers, error: countError } = await db
    .from('guide_group_tour_members')
    .select('id', { count: 'exact', head: true })
    .eq('group_tour_id', groupTourId);

  if (countError) return { error: countError.message };

  let tourDeleted = false;

  if ((remainingMembers || 0) === 0) {
    const { error: deleteTourError } = await db
      .from('guide_group_tours')
      .delete()
      .eq('id', groupTourId)
      .eq('status', 'completed');

    if (deleteTourError) return { error: deleteTourError.message };
    tourDeleted = true;
  }

  return {
    finalized: true,
    deleted: true,
    tourDeleted,
    message: tourDeleted
      ? 'Payment and rating completed. The completed group tour was removed.'
      : 'Payment and rating completed. The participant was removed from the completed group tour.',
  };
}

async function rateCompletedGroupTour(
  db,
  visitorId,
  groupTourId,
  memberId,
  ratingValue
) {
  const rating = Number.parseInt(ratingValue, 10);

  if (!Number.isInteger(rating) || rating < 1 || rating > 5) {
    return { error: 'rating must be an integer from 1 to 5.' };
  }

  const { data: member, error: memberError } = await db
    .from('guide_group_tour_members')
    .select('id,group_tour_id,visitor_id,payment_status,visitor_rating')
    .eq('id', memberId)
    .eq('group_tour_id', groupTourId)
    .eq('visitor_id', visitorId)
    .maybeSingle();

  if (memberError) return { error: memberError.message };
  if (!member) return { error: 'Group-tour membership not found.' };

  const { data: tour, error: tourError } = await db
    .from('guide_group_tours')
    .select('id,status')
    .eq('id', groupTourId)
    .maybeSingle();

  if (tourError) return { error: tourError.message };
  if (!tour) return { error: 'Group tour not found.' };
  if (String(tour.status || '').toLowerCase() !== 'completed') {
    return { error: 'The guide can be rated after the group tour is completed.' };
  }

  const { data: updated, error: updateError } = await db
    .from('guide_group_tour_members')
    .update({
      visitor_rating: rating,
      rated_at: new Date().toISOString(),
      updated_at: new Date().toISOString(),
    })
    .eq('id', memberId)
    .eq('visitor_id', visitorId)
    .select('*')
    .single();

  if (updateError) return { error: updateError.message };

  const finalization = await finalizeGroupMemberWhenReady(
    db,
    groupTourId,
    memberId
  );

  if (finalization.error) return finalization;

  return {
    member: finalization.deleted ? null : updated,
    ...finalization,
    message: finalization.deleted
      ? finalization.message
      : 'Rating saved. Waiting for the guide to confirm payment.',
  };
}

async function confirmGroupMemberPayment(db, profileId, groupTourId, memberId) {
  const guide = await getGuideProfileByProfileId(db, profileId);
  if (!guide) return { error: 'Guide profile not found.' };

  const { data: tour, error: tourError } = await db
    .from('guide_group_tours')
    .select('id,guide_id,price_per_person,status')
    .eq('id', groupTourId)
    .eq('guide_id', guide.id)
    .maybeSingle();

  if (tourError) return { error: tourError.message };
  if (!tour) return { error: 'Group tour not found.' };
  if (tour.status !== 'completed') {
    return {
      error: 'Complete the group tour before confirming payment.',
    };
  }

  const { data: member, error: memberError } = await db
    .from('guide_group_tour_members')
    .select('*')
    .eq('id', memberId)
    .eq('group_tour_id', groupTourId)
    .maybeSingle();

  if (memberError) return { error: memberError.message };
  if (!member) return { error: 'Participant not found.' };

  let updated = member;

  if (String(member.payment_status || '').toLowerCase() !== 'paid') {
    const { data, error } = await db
      .from('guide_group_tour_members')
      .update({
        payment_status: 'paid',
        guide_confirmed_payment: true,
        paid_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      })
      .eq('id', memberId)
      .select('*')
      .single();

    if (error) return { error: error.message };
    updated = data;
  }

  const finalization = await finalizeGroupMemberWhenReady(
    db,
    groupTourId,
    memberId
  );

  if (finalization.error) return finalization;

  return {
    member: finalization.deleted ? null : updated,
    ...finalization,
    message: finalization.deleted
      ? finalization.message
      : 'Payment confirmed. Waiting for the visitor rating.',
  };
}

module.exports = {
  applyAsGuide,
  getGuideProfileByProfileId,
  setGuideAvailability,
  listGuideAvailability,
  deleteGuideAvailability,
  listAvailableGuides,
  listPublicGuideAvailability,
  createGuideBooking,
  listVisitorBookings,
  listAssignedBookings,
  updateBookingStatusByGuide,
  shareVisitorLiveLocation,
  stopVisitorLiveLocation,
  getAssignedVisitorLiveLocation,
  confirmBookingPaymentByGuide,
  rateCompletedGuideBooking,
  finalizeExpiredBookings,
  listGuidesForAdmin,
  getGuidePlansForAdmin,
  approveGuide,
  rejectGuide,
  listBookingsForAdmin,
  assignGuideByAdmin,
  calculatePrice,
  createGroupTour,
  listGuideGroupTours,
  permanentlyDeleteEndedGroupTours,
  listPublicGroupTours,
  joinGroupTour,
  listVisitorGroupTours,
  updateGroupTourStatus,
  confirmGroupMemberPayment,
  rateCompletedGroupTour,
  shareGroupTourLiveLocation,
  stopGroupTourLiveLocation,
  getGroupMemberLiveLocation,
};
