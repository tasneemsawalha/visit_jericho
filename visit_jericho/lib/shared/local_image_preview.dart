import 'dart:io';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'picked_image.dart';

/// Preview for local files, picked bytes, or remote URLs — safe on Flutter Web.
class LocalImagePreview extends StatelessWidget {
  final String? path;
  final Uint8List? bytes;
  final String? networkUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? fallback;

  const LocalImagePreview({
    super.key,
    this.path,
    this.bytes,
    this.networkUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.fallback,
  });

  factory LocalImagePreview.picked(
    PickedImage image, {
    Key? key,
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
    Widget? fallback,
  }) {
    return LocalImagePreview(
      key: key,
      path: image.path,
      bytes: image.bytes,
      width: width,
      height: height,
      fit: fit,
      fallback: fallback,
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = networkUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: url,
        width: width,
        height: height,
        fit: fit,
        errorWidget: (_, __, ___) =>
            fallback ?? const Icon(Icons.broken_image_outlined),
      );
    }

    if (bytes != null && bytes!.isNotEmpty) {
      return Image.memory(
        bytes!,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) =>
            fallback ?? const Icon(Icons.broken_image_outlined),
      );
    }

    if (!kIsWeb && path != null && path!.isNotEmpty) {
      final file = File(path!);
      if (file.existsSync()) {
        return Image.file(
          file,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, __, ___) =>
              fallback ?? const Icon(Icons.broken_image_outlined),
        );
      }
    }

    return fallback ??
        SizedBox(
          width: width,
          height: height,
          child: const Icon(Icons.image_outlined),
        );
  }
}
