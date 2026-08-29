import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'landmark_image_catalog.dart';

class LandmarkGallery extends StatefulWidget {
  static const wikiHeaders = LandmarkImageCatalog.wikiHeaders;

  final List<String> imageUrls;
  final String Function(String) resolveUrl;
  final double height;

  const LandmarkGallery({
    super.key,
    required this.imageUrls,
    required this.resolveUrl,
    this.height = 280,
  });

  @override
  State<LandmarkGallery> createState() => _LandmarkGalleryState();
}

class _LandmarkGalleryState extends State<LandmarkGallery> {
  late final PageController _pageController;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<String> get _urls =>
      widget.imageUrls.where((url) => url.trim().isNotEmpty).toList();

  @override
  Widget build(BuildContext context) {
    if (_urls.isEmpty) {
      return Container(
        height: widget.height,
        color: const Color(0xFF1E293B),
        child: const Center(
          child: Icon(Icons.photo_library_outlined, color: Colors.white24, size: 48),
        ),
      );
    }

    return SizedBox(
      height: widget.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: _urls.length,
            onPageChanged: (value) => setState(() => _index = value),
            itemBuilder: (context, index) {
              final url = widget.resolveUrl(_urls[index]);
              return GestureDetector(
                onTap: () => _openViewer(context, index),
                child: CachedNetworkImage(
                  imageUrl: url,
                  httpHeaders: LandmarkGallery.wikiHeaders,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(
                    color: const Color(0xFF1E293B),
                    child: const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF4FD1C5),
                      ),
                    ),
                  ),
                  errorWidget: (_, __, ___) => Container(
                    color: const Color(0xFF1E293B),
                    child: const Icon(Icons.broken_image_outlined, color: Colors.white38),
                  ),
                ),
              );
            },
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 100,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.55),
                  ],
                ),
              ),
            ),
          ),
          if (_urls.length > 1)
            Positioned(
              bottom: 14,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_urls.length, (i) {
                  final active = i == _index;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: active ? 18 : 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: active ? const Color(0xFF4FD1C5) : Colors.white38,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  );
                }),
              ),
            ),
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.photo_library_rounded, color: Colors.white, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    '${_index + 1}/${_urls.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openViewer(BuildContext context, int initialIndex) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: AspectRatio(
          aspectRatio: 1,
          child: PageView.builder(
            controller: PageController(initialPage: initialIndex),
            itemCount: _urls.length,
            itemBuilder: (context, index) {
              return InteractiveViewer(
                child: CachedNetworkImage(
                  imageUrl: widget.resolveUrl(_urls[index]),
                  httpHeaders: LandmarkGallery.wikiHeaders,
                  fit: BoxFit.contain,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
