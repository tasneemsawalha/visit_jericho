import 'package:flutter_riverpod/flutter_riverpod.dart';

class EssentialServiceMapRequest {
  final String serviceType;
  final int nonce;

  const EssentialServiceMapRequest({
    required this.serviceType,
    required this.nonce,
  });
}

final essentialServiceMapRequestProvider =
    StateProvider<EssentialServiceMapRequest?>(
  (ref) => null,
);