import 'package:flutter/material.dart';

import 'role_app_shell.dart';

class StudentHome extends StatelessWidget {
  final int initialTab;

  const StudentHome({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return RoleAppShell(role: 'student', initialTab: initialTab);
  }
}
