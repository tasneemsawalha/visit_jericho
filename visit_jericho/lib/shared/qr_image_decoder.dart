import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';
import 'package:zxing2/zxing2.dart';

/// Decodes QR codes from image bytes — works on Windows/desktop (unlike mobile_scanner).
class QrImageDecoder {
  static Future<String?> decodeFile(String path) async {
    final file = File(path);
    if (!await file.exists()) return null;
    return decodeBytes(await file.readAsBytes());
  }

  static String? decodeBytes(Uint8List bytes) {
    final image = img.decodeImage(bytes);
    if (image == null) return null;

    final resized = _maybeResize(image);
    return _decodeImage(resized) ?? _decodeImage(img.grayscale(resized));
  }

  static img.Image _maybeResize(img.Image image) {
    const maxSide = 1600;
    final longest = image.width > image.height ? image.width : image.height;
    if (longest <= maxSide) return image;
    final scale = maxSide / longest;
    return img.copyResize(
      image,
      width: (image.width * scale).round(),
      height: (image.height * scale).round(),
    );
  }

  static String? _decodeImage(img.Image image) {
    final source = RGBLuminanceSource(
      image.width,
      image.height,
      image
          .convert(numChannels: 4)
          .getBytes(order: img.ChannelOrder.abgr)
          .buffer
          .asInt32List(),
    );

    final readers = [
      GlobalHistogramBinarizer(source),
      HybridBinarizer(source),
    ];

    final reader = QRCodeReader();
    for (final binarizer in readers) {
      try {
        final result = reader.decode(BinaryBitmap(binarizer));
        final text = result.text.trim();
        if (text.isNotEmpty) return text;
      } catch (_) {
        // Try next binarizer.
      }
    }
    return null;
  }
}
