import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Active tab index inside [RoleAppShell] (0=Home … 4=Profile).
final roleShellTabProvider = StateProvider<int>((ref) => 0);
