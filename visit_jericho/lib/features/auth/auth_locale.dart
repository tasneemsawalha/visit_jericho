import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AuthLanguage { en, ar }

final authLanguageProvider =
    StateProvider<AuthLanguage>((ref) => AuthLanguage.en);
