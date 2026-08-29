function friendlyAdminError(message) {
  const raw = String(message || '').trim();
  if (!raw) return 'Something went wrong. Please try again.';

  const lower = raw.toLowerCase();

  if (lower.includes('landmarks_destination_slug_fkey')) {
    return 'Invalid or inactive destination.';
  }
  if (lower.includes('activities_landmark_id_fkey')) {
    return 'Selected landmark does not exist. Pick another landmark.';
  }
  if (lower.includes('app_route_landmarks_landmark_slug_fkey')) {
    return 'One of the route stops references a landmark that does not exist.';
  }
  if (lower.includes('duplicate key') || lower.includes('unique constraint')) {
    if (lower.includes('landmarks')) return 'This landmark slug is already in use.';
    if (lower.includes('activities')) return 'This activity slug is already in use.';
    if (lower.includes('essential_services')) return 'This service slug is already in use.';
    if (lower.includes('app_routes')) return 'This route ID is already in use.';
    return 'This ID or slug already exists.';
  }
  if (lower.includes('check constraint')) {
    if (lower.includes('budget_tier')) return 'Budget tier must be free, low, medium, or high.';
    if (lower.includes('visit_effort')) return 'Visit effort must be low, easy, medium, or hard.';
    if (lower.includes('service_type')) {
      return 'Service type is invalid. Choose hospital, pharmacy, supermarket, mall, atm, restaurant, police, or mosque.';
    }
    if (lower.includes('priority_score')) return 'Priority score must be between 0 and 100.';
    return 'One of the values is outside the allowed range.';
  }
  if (raw === 'slug and title_en are required') {
    return 'Slug and English title are required.';
  }
  if (raw === 'id, title_en, and title_ar are required') {
    return 'Route ID, English title, and Arabic title are required.';
  }
  if (raw === 'slug, title_en, and service_type are required') {
    return 'Slug, English title, and service type are required.';
  }

  return raw;
}

module.exports = { friendlyAdminError };
