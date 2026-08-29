import 'dart:convert';
import 'dart:typed_data';

import 'picked_image_path_reader_stub.dart'
    if (dart.library.io) 'picked_image_path_reader_io.dart'
    as path_reader;

/// Local image picked from gallery/files.
///
/// The image bytes work on Web, mobile, and desktop.
/// The path is optional because Flutter Web does not provide a local path.
class PickedImage {
  final String? path;
  final Uint8List bytes;
  final String name;

  const PickedImage({
    this.path,
    required this.bytes,
    required this.name,
  });

  static Future<PickedImage?> fromPath(
    String path,
  ) async {
    final normalizedPath = path.trim();

    if (normalizedPath.isEmpty) {
      return null;
    }

    final bytes =
        await path_reader.readBytesFromPath(
      normalizedPath,
    );

    if (bytes == null || bytes.isEmpty) {
      return null;
    }

    return PickedImage(
      path: normalizedPath,
      bytes: bytes,
      name: normalizedPath
          .split(RegExp(r'[\\/]'))
          .last,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'bytes': base64Encode(bytes),
    };
  }

  static PickedImage? fromJson(
    Map<String, dynamic>? json,
  ) {
    if (json == null) {
      return null;
    }

    final raw =
        json['bytes']?.toString() ?? '';

    if (raw.isEmpty) {
      return null;
    }

    try {
      return PickedImage(
        bytes: base64Decode(raw),
        name:
            (json['name'] ?? 'image.jpg')
                .toString(),
      );
    } catch (_) {
      return null;
    }
  }
}