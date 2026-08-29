const VENDOR_SHOP_TYPES = [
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

const VENDOR_SHOP_TYPE_LABELS = {
  kiosk: { en: 'Kiosk', ar: 'كشك' },
  souvenirs: { en: 'Souvenirs', ar: 'هدايا تذكارية' },
  juice_shop: { en: 'Juice shop', ar: 'محل عصير' },
  cafe: { en: 'Café', ar: 'مقهى' },
  food_drinks: { en: 'Restaurant / Food', ar: 'مطعم / طعام' },
  handicrafts: { en: 'Handicrafts', ar: 'حرف يدوية' },
  local_products: { en: 'Local Products', ar: 'منتجات محلية' },
  pharmacy: { en: 'Pharmacy', ar: 'صيدلية' },
  mini_market: { en: 'Mini Market', ar: 'متجر صغير' },
  other: { en: 'Other', ar: 'أخرى' },
};

const SENSITIVE_SHOP_FIELDS = [
  'name_en',
  'name_ar',
  'shop_type',
  'latitude',
  'longitude',
];

const MAX_PRODUCTS_PER_SHOP = 100;

module.exports = {
  VENDOR_SHOP_TYPES,
  VENDOR_SHOP_TYPE_LABELS,
  SENSITIVE_SHOP_FIELDS,
  MAX_PRODUCTS_PER_SHOP,
};
