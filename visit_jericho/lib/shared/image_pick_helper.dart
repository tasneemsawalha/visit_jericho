import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import 'picked_image.dart';

class ImagePickHelper {
  /// Legacy helper — returns file paths (empty on web; prefer [pickPickedImages]).
  static Future<List<String>> pickImages({int maxCount = 3}) async {
    final picked = await pickPickedImages(maxCount: maxCount);
    return picked
        .map((image) => image.path ?? '')
        .where((path) => path.isNotEmpty)
        .toList();
  }

  static Future<List<PickedImage>> pickPickedImages({int maxCount = 3}) async {
    if (maxCount <= 0) return [];

    if (kIsWeb) {
      return _pickWithFilePicker(maxCount);
    }

    if (_isDesktop) {
      final desktop = await _pickWithFilePicker(maxCount);
      if (desktop.isNotEmpty) return desktop;
    }

    try {
      final picker = ImagePicker();
      final images = await picker.pickMultiImage(imageQuality: 78);
      if (images.isNotEmpty) {
        final results = <PickedImage>[];
        for (final image in images.take(maxCount)) {
          final bytes = await image.readAsBytes();
          results.add(
            PickedImage(
              path: image.path,
              bytes: bytes,
              name: image.name.isNotEmpty ? image.name : 'image.jpg',
            ),
          );
        }
        return results;
      }
    } catch (_) {
      // Fall through to file picker.
    }

    return _pickWithFilePicker(maxCount);
  }

  static bool get _isDesktop =>
      !kIsWeb &&
      (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  static Future<List<PickedImage>> _pickWithFilePicker(int maxCount) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: maxCount > 1,
        withData: kIsWeb,
      );
      if (result == null) return [];

      final picks = <PickedImage>[];
      for (final file in result.files.take(maxCount)) {
        final name = file.name.isNotEmpty ? file.name : 'image.jpg';
        if (kIsWeb) {
          if (file.bytes == null || file.bytes!.isEmpty) continue;
          picks.add(PickedImage(bytes: file.bytes!, name: name));
          continue;
        }
        if (file.path == null || file.path!.isEmpty) continue;
        final bytes = file.bytes ?? await File(file.path!).readAsBytes();
        picks.add(PickedImage(path: file.path, bytes: bytes, name: name));
      }
      return picks;
    } catch (_) {
      return [];
    }
  }
}
