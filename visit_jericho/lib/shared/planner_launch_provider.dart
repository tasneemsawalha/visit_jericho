import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Request from AI chat (or elsewhere) to open Trip Planner with a route.
class PlannerLaunchRequest {
  final String? routeId;
  final List<String>? slugs;
  final String? title;
  final int nonce;

  const PlannerLaunchRequest({
    this.routeId,
    this.slugs,
    this.title,
    required this.nonce,
  });
}

final plannerLaunchProvider = StateProvider<PlannerLaunchRequest?>((ref) => null);
