import 'package:flutter/material.dart';

import '../../core/app_palette.dart';
import '../../shared/app_top_controls.dart';
import 'vendor_menu_controller.dart';

class VendorPageHeader extends StatelessWidget {
  final String title;
  final bool isArabic;
  final Color accent;

  const VendorPageHeader({
    super.key,
    required this.title,
    required this.isArabic,
    this.accent = const Color(0xFF0D9488),
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: palette.borderLight,
            ),
          ),
          child: IconButton(
            padding: EdgeInsets.zero,
            tooltip: isArabic
                ? 'القائمة'
                : 'Menu',
            onPressed: () {
              openVendorMenu(
                isArabic: isArabic,
              );
            },
            icon: Icon(
              Icons.menu_rounded,
              color: accent,
              size: 24,
            ),
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),

        const SizedBox(width: 8),

        const AppTopControls(
          compact: true,
        ),
      ],
    );
  }
}