import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../core/app_palette.dart';
import '../core/app_spacing.dart';

class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = AppSpacing.radiusSm,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Shimmer.fromColors(
      baseColor: palette.surfaceMuted,
      highlightColor: palette.surfaceElevated,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: palette.surfaceMuted,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

class LandmarkLoadingSkeleton extends StatelessWidget {
  const LandmarkLoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.screenH),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          SkeletonBox(width: double.infinity, height: 220, radius: AppSpacing.radiusLg),
          SizedBox(height: 16),
          SkeletonBox(width: 120, height: 14),
          SizedBox(height: 8),
          SkeletonBox(width: double.infinity, height: 28),
          SizedBox(height: 16),
          SkeletonBox(width: double.infinity, height: 80),
        ],
      ),
    );
  }
}
