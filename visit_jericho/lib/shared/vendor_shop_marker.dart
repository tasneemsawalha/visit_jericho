import 'package:flutter/material.dart';

import 'vendor_constants.dart';

class VendorShopMapMarker extends StatelessWidget {
  final String shopType;
  final double size;
  final bool selected;

  const VendorShopMapMarker({
    super.key,
    required this.shopType,
    this.size = 44,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = vendorShopTypeColor(shopType);
    final icon = vendorShopTypeIcon(shopType);
    final borderWidth = selected ? 3.0 : 2.0;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? Colors.amberAccent : Colors.white,
          width: borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: selected ? 8 : 6,
          ),
        ],
      ),
      child: Icon(
        icon,
        color: Colors.white,
        size: size * 0.5,
      ),
    );
  }
}
