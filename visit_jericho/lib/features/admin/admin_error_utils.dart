String friendlyAdminError(Object? raw) {
  final message = raw?.toString().trim() ?? '';
  if (message.isEmpty) return 'Something went wrong. Please try again.';

  final lower = message.toLowerCase();

  if (lower.contains('landmarks_destination_slug_fkey')) {
    return 'Invalid or inactive destination.';
  }
  if (lower.contains('activities_landmark_id_fkey')) {
    return 'Selected landmark does not exist. Pick another landmark.';
  }
  if (lower.contains('app_route_landmarks_landmark_slug_fkey')) {
    return 'One route stop references a landmark that does not exist.';
  }
  if (lower.contains('duplicate key') || lower.contains('unique constraint')) {
    if (lower.contains('landmarks')) return 'This landmark slug is already in use.';
    if (lower.contains('activities')) return 'This activity slug is already in use.';
    if (lower.contains('essential_services')) return 'This service slug is already in use.';
    if (lower.contains('app_routes')) return 'This route ID is already in use.';
    return 'This ID or slug already exists.';
  }
  if (lower.contains('check constraint')) {
    if (lower.contains('budget_tier')) {
      return 'Budget tier must be free, low, medium, or high.';
    }
    if (lower.contains('visit_effort')) {
      return 'Visit effort must be low, easy, medium, or hard.';
    }
    if (lower.contains('service_type')) {
      return 'Choose a valid service type from the list.';
    }
    if (lower.contains('priority_score')) {
      return 'Priority score must be between 0 and 100.';
    }
    return 'One of the values is outside the allowed range.';
  }
  if (message == 'slug and title_en are required') {
    return 'Slug and English title are required.';
  }
  if (message == 'id, title_en, and title_ar are required') {
    return 'Route ID, English title, and Arabic title are required.';
  }
  if (message == 'slug, title_en, and service_type are required') {
    return 'Slug, English title, and service type are required.';
  }
  if (message == 'no valid fields to update') {
    return 'No changes to save.';
  }
  if (message == 'landmarks array required') {
    return 'Add at least one landmark stop to the route.';
  }

  return message;
}

String? adminResponseError(dynamic data, {String fallback = 'Save failed'}) {
  if (data is Map && data['error'] != null) {
    return friendlyAdminError(data['error']);
  }
  return fallback;
}
