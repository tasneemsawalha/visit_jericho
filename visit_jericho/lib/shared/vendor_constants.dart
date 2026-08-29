import 'package:flutter/material.dart';

const kVendorShopTypes = [
  'kiosk',
  'souvenirs',
  'juice_shop',
  'cafe',
  'food_drinks',
  'handicrafts',
  'local_products',
  'pharmacy',
  'mini_market',
  'other',
];

const kVendorShopTypeLabelsEn = {
  'kiosk': 'Kiosk',
  'souvenirs': 'Souvenirs',
  'juice_shop': 'Juice shop',
  'cafe': 'Café',
  'food_drinks': 'Restaurant / Food',
  'handicrafts': 'Handicrafts',
  'local_products': 'Local Products',
  'pharmacy': 'Pharmacy',
  'mini_market': 'Mini Market',
  'other': 'Other',
};

const kVendorShopTypeLabelsAr = {
  'kiosk': 'كشك',
  'souvenirs': 'هدايا تذكارية',
  'juice_shop': 'محل عصير',
  'cafe': 'مقهى',
  'food_drinks': 'مطعم / طعام',
  'handicrafts': 'حرف يدوية',
  'local_products': 'منتجات محلية',
  'pharmacy': 'صيدلية',
  'mini_market': 'متجر صغير',
  'other': 'أخرى',
};

const kVendorShopTypeIcons = {
  'kiosk': Icons.store_mall_directory_rounded,
  'souvenirs': Icons.card_giftcard_rounded,
  'juice_shop': Icons.local_drink_rounded,
  'cafe': Icons.local_cafe_rounded,
  'food_drinks': Icons.restaurant_rounded,
  'handicrafts': Icons.palette_rounded,
  'local_products': Icons.shopping_basket_rounded,
  'pharmacy': Icons.local_pharmacy_rounded,
  'mini_market': Icons.shopping_cart_rounded,
  'other': Icons.storefront_rounded,
};

const kVendorShopTypeColors = {
  'kiosk': Color(0xFF6366F1),
  'souvenirs': Color(0xFFEC4899),
  'juice_shop': Color(0xFFF97316),
  'cafe': Color(0xFF92400E),
  'food_drinks': Color(0xFFEF4444),
  'handicrafts': Color(0xFF8B5CF6),
  'local_products': Color(0xFF22C55E),
  'pharmacy': Color(0xFF0EA5E9),
  'mini_market': Color(0xFF14B8A6),
  'other': Color(0xFF64748B),
};

String vendorShopTypeLabel(String type, bool isArabic) {
  final map = isArabic ? kVendorShopTypeLabelsAr : kVendorShopTypeLabelsEn;
  return map[type] ?? type;
}

IconData vendorShopTypeIcon(String type) {
  return kVendorShopTypeIcons[type] ?? kVendorShopTypeIcons['other']!;
}

Color vendorShopTypeColor(String type) {
  return kVendorShopTypeColors[type] ?? kVendorShopTypeColors['other']!;
}

String vendorStatusLabel(String status, bool isArabic) {
  switch (status) {
    case 'approved':
      return isArabic ? 'معتمد' : 'Approved';
    case 'rejected':
      return isArabic ? 'مرفوض' : 'Rejected';
    case 'suspended':
      return isArabic ? 'موقوف' : 'Suspended';
    default:
      return isArabic ? 'قيد المراجعة' : 'Pending review';
  }
}
