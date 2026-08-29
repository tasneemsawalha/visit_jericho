import 'package:flutter/material.dart';

import '../../core/app_palette.dart';
import '../../data/auth_service.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/navigation_helpers.dart';
import '../../design_system/skeleton_box.dart';
import 'landmark_details_page.dart';
import 'trip_planner_page.dart';

class LandmarkSlugLoaderPage extends StatefulWidget {
  final String slug;

  const LandmarkSlugLoaderPage({super.key, required this.slug});

  @override
  State<LandmarkSlugLoaderPage> createState() => _LandmarkSlugLoaderPageState();
}

class _LandmarkSlugLoaderPageState extends State<LandmarkSlugLoaderPage> {
  final _auth = AuthService();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final response = await _auth.getLandmark(widget.slug);
    if (!mounted) return;

    if (response.statusCode == 200 && response.data is Map) {
      final data = Map<String, dynamic>.from(response.data as Map);
      if (data['landmark'] is Map) {
        final landmark = LandmarkView.fromJson(
          Map<String, dynamic>.from(data['landmark'] as Map),
        );
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => LandmarkDetailsPage(landmark: landmark),
          ),
        );
        return;
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Landmark not found')),
    );
    safeBack(context, fallbackRoute: '/visits');
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final displaySlug = widget.slug.replaceAll('-', ' ');

    return AppScaffold(
      showHeroGradient: true,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Loading landmark…',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                displaySlug,
                style: TextStyle(
                  color: palette.textMuted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 20),
              const LandmarkLoadingSkeleton(),
            ],
          ),
        ),
      ),
    );
  }
}
