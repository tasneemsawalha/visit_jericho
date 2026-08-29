import 'dart:typed_data';

Future<Uint8List?> readBytesFromPath(
  String path,
) async {
  // Flutter Web does not expose local file paths.
  return null;
}