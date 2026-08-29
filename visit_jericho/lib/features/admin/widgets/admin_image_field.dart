import 'package:flutter/material.dart';

import '../../../shared/image_pick_helper.dart';
import '../../../shared/local_image_preview.dart';
import '../../../shared/picked_image.dart';
import '../admin_theme.dart';

class AdminImageField extends StatelessWidget {
  final String label;
  final String? imageUrl;
  final List<String> galleryUrls;
  final bool uploading;
  final ValueChanged<String?> onCoverChanged;
  final ValueChanged<List<String>> onGalleryChanged;
  final Future<String?> Function(PickedImage image) onUploadCover;
  final Future<List<String>> Function(List<PickedImage> images) onUploadGallery;

  const AdminImageField({
    super.key,
    required this.label,
    required this.imageUrl,
    required this.galleryUrls,
    required this.uploading,
    required this.onCoverChanged,
    required this.onGalleryChanged,
    required this.onUploadCover,
    required this.onUploadGallery,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AdminTheme.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 10),
        _CoverPreview(url: imageUrl),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: uploading ? null : () => _pickCover(context),
                icon: uploading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.upload_rounded, size: 18),
                label: Text(imageUrl == null || imageUrl!.isEmpty
                    ? 'Upload cover'
                    : 'Replace cover'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AdminTheme.accent,
                  side: BorderSide(color: AdminTheme.accent.withValues(alpha: 0.35)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            if (imageUrl != null && imageUrl!.isNotEmpty) ...[
              const SizedBox(width: 8),
              IconButton(
                onPressed: uploading ? null : () => onCoverChanged(null),
                icon: const Icon(Icons.delete_outline_rounded, color: AdminTheme.danger),
                tooltip: 'Remove cover',
              ),
            ],
          ],
        ),
        if (galleryUrls.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Gallery (${galleryUrls.length})',
            style: const TextStyle(
              color: AdminTheme.textSecondary,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: galleryUrls
                .map(
                  (url) => _GalleryThumb(
                    url: url,
                    onRemove: uploading
                        ? null
                        : () => onGalleryChanged(
                              galleryUrls.where((u) => u != url).toList(),
                            ),
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: uploading || galleryUrls.length >= 6 ? null : () => _pickGallery(context),
          icon: const Icon(Icons.collections_rounded, size: 18),
          label: Text('Add gallery photos (${galleryUrls.length}/6)'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AdminTheme.textSecondary,
            side: const BorderSide(color: AdminTheme.border),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
          ),
        ),
      ],
    );
  }

  Future<void> _pickCover(BuildContext context) async {
    final images = await ImagePickHelper.pickPickedImages(maxCount: 1);
    if (images.isEmpty) return;
    final url = await onUploadCover(images.first);
    if (url != null && url.isNotEmpty) onCoverChanged(url);
  }

  Future<void> _pickGallery(BuildContext context) async {
    final remaining = 6 - galleryUrls.length;
    if (remaining <= 0) return;
    final images = await ImagePickHelper.pickPickedImages(maxCount: remaining);
    if (images.isEmpty) return;
    final urls = await onUploadGallery(images);
    if (urls.isNotEmpty) onGalleryChanged([...galleryUrls, ...urls]);
  }
}

class _CoverPreview extends StatelessWidget {
  final String? url;

  const _CoverPreview({required this.url});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 180,
      decoration: BoxDecoration(
        color: AdminTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AdminTheme.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: url == null || url!.isEmpty
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.image_outlined, color: AdminTheme.textMuted, size: 36),
                  SizedBox(height: 8),
                  Text('No cover image yet', style: TextStyle(color: AdminTheme.textMuted)),
                ],
              ),
            )
          : _ImagePreview(url: url!),
    );
  }
}

class _GalleryThumb extends StatelessWidget {
  final String url;
  final VoidCallback? onRemove;

  const _GalleryThumb({required this.url, this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(width: 84, height: 84, child: _ImagePreview(url: url)),
        ),
        if (onRemove != null)
          Positioned(
            top: 4,
            right: 4,
            child: InkWell(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close_rounded, color: Colors.white, size: 14),
              ),
            ),
          ),
      ],
    );
  }
}

class _ImagePreview extends StatelessWidget {
  final String url;

  const _ImagePreview({required this.url});

  @override
  Widget build(BuildContext context) {
    if (url.startsWith('http')) {
      return LocalImagePreview(networkUrl: url, fit: BoxFit.cover);
    }
    return LocalImagePreview(path: url, fit: BoxFit.cover);
  }
}
