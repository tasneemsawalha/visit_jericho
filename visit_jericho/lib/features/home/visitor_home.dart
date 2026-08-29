import 'package:flutter/material.dart';

import 'role_app_shell.dart';

class VisitorHome extends StatelessWidget {
  final int initialTab;

  const VisitorHome({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return RoleAppShell(role: 'visitor', initialTab: initialTab);
  }
}
