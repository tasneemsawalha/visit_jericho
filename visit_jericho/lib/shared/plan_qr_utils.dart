class PlanQrPayload {
  final String? routeId;
  final List<String> slugs;
  final String? title;

  const PlanQrPayload({
    this.routeId,
    required this.slugs,
    this.title,
  });
}

class PlanQr {
  static const prefix = 'visit-jericho:plan:';

  static String encode({
    required List<String> slugs,
    String? routeId,
    String? title,
  }) {
    final cleanSlugs = slugs.map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final route = (routeId ?? '').trim();
    final planTitle = (title ?? '').trim();
    return '$prefix$route|${cleanSlugs.join(',')}|$planTitle';
  }

  static PlanQrPayload? parse(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith(prefix)) return null;
    final body = trimmed.substring(prefix.length);
    final parts = body.split('|');
    if (parts.length < 2) return null;

    final routeId = parts[0].trim();
    final slugs = parts[1]
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (slugs.isEmpty) return null;

    final title = parts.length > 2 ? parts.sublist(2).join('|').trim() : null;
    return PlanQrPayload(
      routeId: routeId.isEmpty ? null : routeId,
      slugs: slugs,
      title: title != null && title.isNotEmpty ? title : null,
    );
  }

  static String plannerPath({
    required List<String> slugs,
    String? routeId,
    String? title,
  }) {
    final params = <String, String>{
      'slugs': slugs.join(','),
      if (routeId != null && routeId.isNotEmpty) 'routeId': routeId,
      if (title != null && title.isNotEmpty) 'title': title,
    };
    return Uri(path: '/planner', queryParameters: params).toString();
  }
}
