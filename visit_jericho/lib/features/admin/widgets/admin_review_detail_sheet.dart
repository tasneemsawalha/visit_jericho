import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../admin_theme.dart';

Future<void> showAdminReviewDetail(
  BuildContext context,
  Map<String, dynamic> review,
) {
  final profile = review['profiles'] is Map
      ? Map<String, dynamic>.from(review['profiles'] as Map)
      : <String, dynamic>{};
  final landmark = review['landmarks'] is Map
      ? Map<String, dynamic>.from(review['landmarks'] as Map)
      : <String, dynamic>{};
  final photoUrls = (review['photo_urls'] as List? ?? const [])
      .map((e) => e.toString())
      .where((u) => u.isNotEmpty)
      .toList();
  final comment = (review['comment'] ?? '').toString();
  final rating = review['rating'];
  final createdAt = (review['created_at'] ?? '').toString();

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AdminTheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        builder: (context, scrollController) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: ListView(
              controller: scrollController,
              children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AdminTheme.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  landmark['title_en']?.toString() ?? 'Landmark review',
                  style: AdminTheme.pageTitle.copyWith(fontSize: 20),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFBBF24).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '★ $rating',
                        style: const TextStyle(
                          color: Color(0xFFB45309),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        profile['full_name']?.toString() ??
                            profile['email']?.toString() ??
                            'User',
                        style: const TextStyle(
                          color: AdminTheme.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                if (createdAt.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    createdAt.length >= 10 ? createdAt.substring(0, 10) : createdAt,
                    style: const TextStyle(color: AdminTheme.textMuted, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 16),
                const Text(
                  'Comment',
                  style: TextStyle(
                    color: AdminTheme.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AdminTheme.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AdminTheme.border),
                  ),
                  child: Text(
                    comment.isNotEmpty ? comment : 'No written comment.',
                    style: const TextStyle(
                      color: AdminTheme.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ),
                if (photoUrls.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    'Photos (${photoUrls.length})',
                    style: const TextStyle(
                      color: AdminTheme.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...photoUrls.map((url) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            onTap: () => _openFullImage(context, url),
                            child: CachedNetworkImage(
                              imageUrl: url,
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              placeholder: (_, __) => Container(
                                height: 200,
                                color: AdminTheme.surfaceElevated,
                                alignment: Alignment.center,
                                child: const CircularProgressIndicator(
                                  color: AdminTheme.accent,
                                  strokeWidth: 2,
                                ),
                              ),
                              errorWidget: (_, __, ___) => Container(
                                height: 120,
                                color: AdminTheme.surfaceElevated,
                                alignment: Alignment.center,
                                child: const Text(
                                  'Could not load image',
                                  style: TextStyle(color: AdminTheme.textMuted),
                                ),
                              ),
                            ),
                          ),
                        ),
                      )),
                ],
              ],
            ),
          );
        },
      );
    },
  );
}

void _openFullImage(BuildContext context, String url) {
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.black,
      insetPadding: const EdgeInsets.all(16),
      child: Stack(
        children: [
          InteractiveViewer(
            child: CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.contain,
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
          ),
        ],
      ),
    ),
  );
}
