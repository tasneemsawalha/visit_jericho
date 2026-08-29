import 'package:flutter/material.dart';

import 'vendor_app_shell.dart';

class VendorHome extends StatelessWidget {
  final int initialTab;

  const VendorHome({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    return VendorAppShell(initialTab: initialTab);
  }
}
