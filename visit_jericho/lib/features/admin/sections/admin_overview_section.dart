import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';

class AdminOverviewSection extends StatefulWidget {
  final String token;
  final String destinationSlug;
  final void Function(int section)? onNavigate;

  const AdminOverviewSection({
    super.key,
    required this.token,
    required this.destinationSlug,
    this.onNavigate,
  });

  @override
  State<AdminOverviewSection> createState() => _AdminOverviewSectionState();
}

class _AdminOverviewSectionState extends State<AdminOverviewSection> {
  final _admin = AdminService();
  Map<String, int>? _stats;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminOverviewSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destinationSlug != widget.destinationSlug) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final resp = await _admin.getOverview(widget.token, destinationSlug: widget.destinationSlug);
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      final data = Map<String, dynamic>.from(resp.data as Map);
      final overview = data['overview'] is Map
          ? Map<String, dynamic>.from(data['overview'] as Map)
          : <String, dynamic>{};
      setState(() {
        _stats = overview.map((k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0));
        _loading = false;
      });
    } else {
      setState(() {
        _error = (resp.data is Map ? resp.data['error'] : null)?.toString() ??
            'Could not load overview';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
   final width =
    MediaQuery.sizeOf(context).width;

final wide = width > 700;

final columns =
    width < 430
        ? 1
        : wide
            ? 3
            : 2;

    return AdminScaffoldBody(
      title: 'Dashboard',
      subtitle: 'Live database counts — edits apply instantly across visitor, student, and family apps.',
      action: IconButton(
        onPressed: _load,
        style: IconButton.styleFrom(
          backgroundColor: AdminTheme.accentLight,
          foregroundColor: AdminTheme.textSecondary,
        ),
        icon: const Icon(Icons.refresh_rounded, size: 20),
      ),
      child: _loading
          ? const Center(child: CircularProgressIndicator(color: AdminTheme.accent))
          : _error != null
              ? Center(child: AdminErrorBanner(message: _error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  color: AdminTheme.accent,
                  child: ListView(
                    children: [
                      AdminTheme.glassPanel(
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    AdminTheme.accent.withValues(alpha: 0.25),
                                    AdminTheme.accentMuted.withValues(alpha: 0.12),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.hub_rounded,
                                color: AdminTheme.accent,
                              ),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Content management',
                                    style: TextStyle(
                                      color: AdminTheme.textPrimary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Manage landmarks, routes, prices, and map services in one place.',
                                    style: TextStyle(
                                      color: AdminTheme.textMuted,
                                      fontSize: 12,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: columns,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                       childAspectRatio:
    width < 430
        ? 2.15
        : wide
            ? 1.55
            : 1.05,
                        children: [
  AdminStatCard(
    label: 'Landmarks',
    value:
        '${_stats?['landmarks'] ?? 0}',
    icon: Icons.place_rounded,
    tint: AdminTheme.statTints[0],
    onTap: () =>
        widget.onNavigate?.call(2),
  ),

  AdminStatCard(
    label: 'Quizzes',
    value:
        '${_stats?['quizzes'] ?? 0}',
    icon: Icons.quiz_rounded,
    tint: AdminTheme.statTints[1],
    onTap: () =>
        widget.onNavigate?.call(3),
  ),

  AdminStatCard(
    label: 'Routes',
    value:
        '${_stats?['routes'] ?? 0}',
    icon: Icons.route_rounded,
    tint: AdminTheme.statTints[2],
    onTap: () =>
        widget.onNavigate?.call(4),
  ),

  AdminStatCard(
    label: 'Activities',
    value:
        '${_stats?['activities'] ?? 0}',
    icon:
        Icons.local_activity_rounded,
    tint: AdminTheme.statTints[3],
    onTap: () =>
        widget.onNavigate?.call(5),
  ),

  AdminStatCard(
    label: 'Essential services',
    value:
        '${_stats?['essentialServices'] ?? 0}',
    icon:
        Icons.medical_services_rounded,
    tint: AdminTheme.statTints[4],
    onTap: () =>
        widget.onNavigate?.call(6),
  ),

  AdminStatCard(
    label: 'Vendor requests',
    value:
        '${_stats?['pendingVendorShops'] ?? 0}',
    icon: Icons.storefront_rounded,
    tint: AdminTheme.statTints[0],
    onTap: () =>
        widget.onNavigate?.call(7),
  ),

  AdminStatCard(
    label: 'Approved guides',
    value:
        '${_stats?['approvedGuides'] ?? 0}',
    icon: Icons.badge_rounded,
    tint: AdminTheme.statTints[1],
    onTap: () =>
        widget.onNavigate?.call(8),
  ),

  AdminStatCard(
    label: 'Users',
    value:
        '${_stats?['users'] ?? 0}',
    icon: Icons.people_rounded,
    tint: AdminTheme.statTints[4],
    onTap: () =>
        widget.onNavigate?.call(9),
  ),

  AdminStatCard(
    label: 'Reviews',
    value:
        '${_stats?['reviews'] ?? 0}',
    icon:
        Icons.rate_review_rounded,
    tint: AdminTheme.statTints[5],
    onTap: () =>
        widget.onNavigate?.call(10),
  ),
],
                      ),
                    ],
                  ),
                ),
    );
  }
}
