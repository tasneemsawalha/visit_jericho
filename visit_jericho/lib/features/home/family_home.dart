import 'package:flutter/material.dart';

import 'role_app_shell.dart';

class FamilyHome extends StatelessWidget {
  final int initialTab;

  const FamilyHome({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return RoleAppShell(role: 'family', initialTab: initialTab);
  }
}
