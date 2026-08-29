class LandmarkQr {
  static const prefix = 'visit-jericho:landmark:';

  static String encode(String slug) => '$prefix$slug';

  static String? parseSlug(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith(prefix)) {
      final slug = trimmed.substring(prefix.length).trim();
      return slug.isEmpty ? null : slug;
    }
    if (trimmed.contains('/landmark/')) {
      final parts = trimmed.split('/landmark/');
      final slug = parts.last.split('?').first.trim();
      return slug.isEmpty ? null : slug;
    }
    if (RegExp(r'^[a-z0-9-]+$').hasMatch(trimmed)) {
      return trimmed;
    }
    return null;
  }
}
