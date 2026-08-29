const {
  VENDOR_SHOP_TYPES,
  VENDOR_SHOP_TYPE_LABELS,
  SENSITIVE_SHOP_FIELDS,
  MAX_PRODUCTS_PER_SHOP,
} = require('../constants/vendorShopTypes');

function nowIso() {
  return new Date().toISOString();
}

function normalizeShopType(value) {
  const type = String(value || 'other').toLowerCase().trim();
  return VENDOR_SHOP_TYPES.includes(type) ? type : 'other';
}

function parseCoordinate(value) {
  if (value === undefined || value === null || value === '') {
    return null;
  }

  const num = Number(value);
  return Number.isFinite(num) ? num : null;
}

function parsePrice(value) {
  const num = Number(value);

  if (!Number.isFinite(num) || num < 0) {
    return null;
  }

  return Math.round(num * 100) / 100;
}

function parseBoolean(value) {
  if (
    value === true ||
    value === 1 ||
    value === '1' ||
    String(value).trim().toLowerCase() === 'true'
  ) {
    return true;
  }

  if (
    value === false ||
    value === 0 ||
    value === '0' ||
    String(value).trim().toLowerCase() === 'false'
  ) {
    return false;
  }

  return null;
}

function parseNonNegativeInteger(value) {
  const num = Number(value);

  if (!Number.isInteger(num) || num < 0) {
    return null;
  }

  return num;
}

function parsePositiveInteger(value) {
  const num = Number(value);

  if (!Number.isInteger(num) || num <= 0) {
    return null;
  }

  return num;
}


function normalizePhone(value) {
  const phone = String(value || '').trim();
  return phone || null;
}

function normalizeWebsite(value) {
  let website = String(value || '').trim();

  if (!website) {
    return null;
  }

  if (!/^https?:\/\//i.test(website)) {
    website = `https://${website}`;
  }

  return website;
}

function shopTypeLabel(type, isArabic = false) {
  const meta =
    VENDOR_SHOP_TYPE_LABELS[type] ||
    VENDOR_SHOP_TYPE_LABELS.other;

  return isArabic ? meta.ar : meta.en;
}

function mapShopRow(row, { includePending = false } = {}) {
  if (!row) return null;

  const pending =
    includePending &&
    row.has_pending_review &&
    row.pending_changes
      ? row.pending_changes
      : null;

  const nameEn = pending?.name_en ?? row.name_en;
  const nameAr = pending?.name_ar ?? row.name_ar;
  const shopType = pending?.shop_type ?? row.shop_type;

  const latitude =
    pending?.latitude !== undefined
      ? pending.latitude
      : row.latitude;

  const longitude =
    pending?.longitude !== undefined
      ? pending.longitude
      : row.longitude;

  const phone =
    pending?.phone !== undefined
      ? pending.phone
      : row.phone;

  const websiteUrl =
    pending?.website_url !== undefined
      ? pending.website_url
      : row.website_url;

  return {
    id: row.id,
    ownerProfileId: row.owner_profile_id,

    nameEn,
    nameAr: nameAr || '',

    shopType,
    shopTypeLabelEn: shopTypeLabel(shopType, false),
    shopTypeLabelAr: shopTypeLabel(shopType, true),

    descriptionEn: row.description_en || '',
    descriptionAr: row.description_ar || '',

    latitude,
    longitude,

    city: row.city || 'Jericho',
    country: row.country || 'Palestine',
    destinationSlug: row.destination_slug || 'jericho-palestine',

    coverImageUrl: row.cover_image_url || '',
    openingHours: row.opening_hours || '',

    phone: phone || '',
    websiteUrl: websiteUrl || '',

acceptsOnlineOrders:
  row.accepts_online_orders === true,

supportsPickup:
  row.supports_pickup !== false,

supportsDelivery:
  row.supports_delivery === true,

deliveryFee:
  Number(row.delivery_fee || 0),

minimumOrder:
  Number(row.minimum_order || 0),


    status: row.status,
rejectionReason: row.rejection_reason || '',

verificationRequired:
  row.verification_required !== false,

    hasPendingReview: Boolean(row.has_pending_review),
    pendingChanges: pending,

    isActive: row.is_active !== false,

    createdAt: row.created_at,
    updatedAt: row.updated_at,

    hasLocation:
      latitude != null &&
      longitude != null,

    liveShopType: row.shop_type,
    liveNameEn: row.name_en,
    liveNameAr: row.name_ar || '',

    liveLatitude: row.latitude,
    liveLongitude: row.longitude,

    livePhone: row.phone || '',
    liveWebsiteUrl: row.website_url || '',
  };
}

function mapProductRow(row) {
  if (!row) return null;

  return {
    id: row.id,
    shopId: row.shop_id,

    nameEn: row.name_en,
    nameAr: row.name_ar || '',

    descriptionEn: row.description_en || '',
    descriptionAr: row.description_ar || '',

    price: Number(row.price),
    currency: row.currency || 'ILS',

    imageUrl: row.image_url || '',

   isAvailable: row.is_available !== false,

stockQuantity:
  Number(row.stock_quantity ?? 0),

maxPerOrder:
  Number(row.max_per_order ?? 10),

sortOrder: row.sort_order ?? 0,

    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function pickShopPayload(body = {}) {
  const out = {};

  if (
    body.name_en !== undefined ||
    body.nameEn !== undefined
  ) {
    out.name_en = String(
      body.name_en ??
      body.nameEn ??
      ''
    ).trim();
  }

  if (
    body.name_ar !== undefined ||
    body.nameAr !== undefined
  ) {
    out.name_ar = String(
      body.name_ar ??
      body.nameAr ??
      ''
    ).trim();
  }

  if (
    body.shop_type !== undefined ||
    body.shopType !== undefined
  ) {
    out.shop_type = normalizeShopType(
      body.shop_type ??
      body.shopType
    );
  }

  if (
    body.description_en !== undefined ||
    body.descriptionEn !== undefined
  ) {
    out.description_en = String(
      body.description_en ??
      body.descriptionEn ??
      ''
    ).trim();
  }

  if (
    body.description_ar !== undefined ||
    body.descriptionAr !== undefined
  ) {
    out.description_ar = String(
      body.description_ar ??
      body.descriptionAr ??
      ''
    ).trim();
  }

  if (body.latitude !== undefined) {
    out.latitude = parseCoordinate(body.latitude);
  }

  if (body.longitude !== undefined) {
    out.longitude = parseCoordinate(body.longitude);
  }

  if (body.city !== undefined) {
    out.city =
      String(body.city || 'Jericho').trim() ||
      'Jericho';
  }

  if (body.country !== undefined) {
    out.country =
      String(body.country || 'Palestine').trim() ||
      'Palestine';
  }

  if (
    body.destination_slug !== undefined ||
    body.destinationSlug !== undefined
  ) {
    out.destination_slug = String(
      body.destination_slug ?? body.destinationSlug ?? ''
    ).trim() || 'jericho-palestine';
  }

  if (
    body.cover_image_url !== undefined ||
    body.coverImageUrl !== undefined
  ) {
    out.cover_image_url =
      String(
        body.cover_image_url ??
        body.coverImageUrl ??
        ''
      ).trim() || null;
  }

  if (
    body.opening_hours !== undefined ||
    body.openingHours !== undefined
  ) {
    out.opening_hours =
      String(
        body.opening_hours ??
        body.openingHours ??
        ''
      ).trim() || null;
  }

  if (body.phone !== undefined) {
    out.phone = normalizePhone(body.phone);
  }

  if (
    body.website_url !== undefined ||
    body.websiteUrl !== undefined
  ) {
    out.website_url = normalizeWebsite(
      body.website_url ??
      body.websiteUrl
    );
  }




  if (
  body.accepts_online_orders !== undefined ||
  body.acceptsOnlineOrders !== undefined
) {
  const value = parseBoolean(
    body.accepts_online_orders ??
    body.acceptsOnlineOrders
  );

  if (value != null) {
    out.accepts_online_orders = value;
  }
}

if (
  body.supports_pickup !== undefined ||
  body.supportsPickup !== undefined
) {
  const value = parseBoolean(
    body.supports_pickup ??
    body.supportsPickup
  );

  if (value != null) {
    out.supports_pickup = value;
  }
}

if (
  body.supports_delivery !== undefined ||
  body.supportsDelivery !== undefined
) {
  const value = parseBoolean(
    body.supports_delivery ??
    body.supportsDelivery
  );

  if (value != null) {
    out.supports_delivery = value;
  }
}

if (
  body.delivery_fee !== undefined ||
  body.deliveryFee !== undefined
) {
  const value = parsePrice(
    body.delivery_fee ??
    body.deliveryFee
  );

  if (value != null) {
    out.delivery_fee = value;
  }
}

if (
  body.minimum_order !== undefined ||
  body.minimumOrder !== undefined
) {
  const value = parsePrice(
    body.minimum_order ??
    body.minimumOrder
  );

  if (value != null) {
    out.minimum_order = value;
  }
}

  return out;
}

function pickProductPayload(body = {}) {
  const out = {};

  if (
    body.name_en !== undefined ||
    body.nameEn !== undefined
  ) {
    out.name_en = String(
      body.name_en ??
      body.nameEn ??
      ''
    ).trim();
  }

  if (
    body.name_ar !== undefined ||
    body.nameAr !== undefined
  ) {
    out.name_ar = String(
      body.name_ar ??
      body.nameAr ??
      ''
    ).trim();
  }

  if (
    body.description_en !== undefined ||
    body.descriptionEn !== undefined
  ) {
    out.description_en = String(
      body.description_en ??
      body.descriptionEn ??
      ''
    ).trim();
  }

  if (
    body.description_ar !== undefined ||
    body.descriptionAr !== undefined
  ) {
    out.description_ar = String(
      body.description_ar ??
      body.descriptionAr ??
      ''
    ).trim();
  }

  if (body.price !== undefined) {
    const price = parsePrice(body.price);

    if (price != null) {
      out.price = price;
    }
  }

  if (body.currency !== undefined) {
    out.currency =
      String(body.currency || 'ILS')
        .trim()
        .toUpperCase() ||
      'ILS';
  }

  if (
    body.image_url !== undefined ||
    body.imageUrl !== undefined
  ) {
    out.image_url =
      String(
        body.image_url ??
        body.imageUrl ??
        ''
      ).trim() || null;
  }

  if (
    body.is_available !== undefined ||
    body.isAvailable !== undefined
  ) {
    out.is_available = Boolean(
      body.is_available ??
      body.isAvailable
    );
  }

  if (
    body.sort_order !== undefined ||
    body.sortOrder !== undefined
  ) {
    const order = Number(
      body.sort_order ??
      body.sortOrder
    );

    if (Number.isFinite(order)) {
      out.sort_order = Math.trunc(order);
    }
  }


if (
  body.stock_quantity !== undefined ||
  body.stockQuantity !== undefined
) {
  const value = parseNonNegativeInteger(
    body.stock_quantity ??
    body.stockQuantity
  );

  if (value != null) {
    out.stock_quantity = value;
  }
}

if (
  body.max_per_order !== undefined ||
  body.maxPerOrder !== undefined
) {
  const value = parsePositiveInteger(
    body.max_per_order ??
    body.maxPerOrder
  );

  if (value != null) {
    out.max_per_order = value;
  }
}


  return out;
}

function sensitiveChanges(existing, updates) {
  const changes = {};

  for (const field of SENSITIVE_SHOP_FIELDS) {
    if (updates[field] === undefined) {
      continue;
    }

    const before = existing[field];
    const after = updates[field];

    if (
      field === 'latitude' ||
      field === 'longitude'
    ) {
      if (before !== after) {
        changes[field] = after;
      }

      continue;
    }

    if (
      String(before || '') !==
      String(after || '')
    ) {
      changes[field] = after;
    }
  }

  return changes;
}

async function getShopByOwnerId(
  supabaseAdmin,
  profileId
) {
  const { data, error } = await supabaseAdmin
    .from('vendor_shops')
    .select('*')
    .eq('owner_profile_id', profileId)
    .maybeSingle();

  if (error) throw error;

  return data;
}

async function createShopForOwner(
  supabaseAdmin,
  profileId,
  body = {},
  options = {}
) {
  const existing = await getShopByOwnerId(
    supabaseAdmin,
    profileId
  );

  if (existing) {
    return {
      error: 'Shop already exists for this account',
      shop: mapShopRow(
        existing,
        { includePending: true }
      ),
    };
  }

  const payload = pickShopPayload(body);

  const { data: ownerProfile, error: ownerProfileError } = await supabaseAdmin
    .from('profiles')
    .select('city,country,destination_slug')
    .eq('id', profileId)
    .maybeSingle();
  if (ownerProfileError) throw ownerProfileError;

  const commissionTermsRate =
  Number(options.commissionTermsRate);

const commissionTermsAcceptedAt =
  options.commissionTermsAcceptedAt
    ? String(
        options.commissionTermsAcceptedAt
      )
    : null;

  if (!payload.name_en) {
    return {
      error: 'Shop name is required',
    };
  }

  const row = {
    owner_profile_id: profileId,

    name_en: payload.name_en,
    name_ar: payload.name_ar || '',

    shop_type:
      payload.shop_type ||
      normalizeShopType(body.shopType),

    description_en:
      payload.description_en || '',

    description_ar:
      payload.description_ar || '',

    latitude:
      payload.latitude ?? null,

    longitude:
      payload.longitude ?? null,

    city:
      payload.city || ownerProfile?.city || '',

    country:
      payload.country || ownerProfile?.country || 'Palestine',

    destination_slug:
      payload.destination_slug || ownerProfile?.destination_slug || null,

    cover_image_url:
      payload.cover_image_url || null,

    opening_hours:
      payload.opening_hours || null,

    phone:
      payload.phone || null,

    website_url:
  payload.website_url || null,

accepts_online_orders:
  payload.accepts_online_orders ?? false,

supports_pickup:
  payload.supports_pickup ?? true,

supports_delivery:
  payload.supports_delivery ?? false,

delivery_fee:
  payload.delivery_fee ?? 0,

minimum_order:
  payload.minimum_order ?? 0,

// لا تُفعّل العمولة قبل موافقة الأدمن.
commission_rate: 0,

// النسبة التي وافق عليها الفندور.
commission_terms_rate:
  Number.isFinite(
    commissionTermsRate
  )
    ? commissionTermsRate
    : null,

// تاريخ موافقة الفندور.
commission_terms_accepted_at:
  commissionTermsAcceptedAt,

status: 'pending',

updated_at: nowIso(),
  };

  const { data, error } = await supabaseAdmin
    .from('vendor_shops')
    .insert(row)
    .select('*')
    .single();

  if (error) throw error;

  return {
    shop: mapShopRow(
      data,
      { includePending: true }
    ),
  };
}

async function updateShopByOwner(
  supabaseAdmin,
  profileId,
  body = {}
) {
  const existing = await getShopByOwnerId(
    supabaseAdmin,
    profileId
  );

  if (!existing) {
    return createShopForOwner(
      supabaseAdmin,
      profileId,
      body
    );
  }

  const updates = pickShopPayload(body);

  if (
    updates.name_en !== undefined &&
    !updates.name_en
  ) {
    return {
      error: 'Shop name cannot be empty',
    };
  }

  const direct = {};
  const sensitive = sensitiveChanges(
    existing,
    updates
  );

  for (const [key, value] of Object.entries(updates)) {
    if (SENSITIVE_SHOP_FIELDS.includes(key)) {
      continue;
    }

    direct[key] = value;
  }

  direct.updated_at = nowIso();

 /*
 * محل مرفوض وأعاد الفندور إرساله
 * بعد تغيير حقل حساس.
 */
if (
  existing.status === 'rejected' &&
  Object.keys(sensitive).length > 0
) {
  direct.status = 'pending';
  direct.rejection_reason = null;

  /*
   * نخزن التغييرات حتى يستطيع الأدمن
   * معرفة ما الذي غيّره الفندور.
   */
  direct.has_pending_review = true;

  direct.pending_changes = {
    ...(existing.pending_changes || {}),
    ...sensitive,
  };
} else if (
  existing.status === 'approved' &&
  Object.keys(sensitive).length > 0
) {
  /*
   * محل معتمد عدّل حقلًا حساسًا.
   */
  direct.has_pending_review = true;

  direct.pending_changes = {
    ...(existing.pending_changes || {}),
    ...sensitive,
  };
} else if (
  Object.keys(sensitive).length > 0
) {
  /*
   * محل جديد أو غير معتمد.
   */
  Object.assign(
    direct,
    sensitive,
  );

  if (
    existing.status !== 'suspended'
  ) {
    direct.status = 'pending';
  }
}

  const { data, error } = await supabaseAdmin
    .from('vendor_shops')
    .update(direct)
    .eq('id', existing.id)
    .select('*')
    .single();

  if (error) throw error;

  return {
    shop: mapShopRow(
      data,
      { includePending: true }
    ),
  };
}

async function listProductsForShop(
  supabaseAdmin,
  shopId
) {
  const { data, error } = await supabaseAdmin
    .from('vendor_products')
    .select('*')
    .eq('shop_id', shopId)
    .order('sort_order', { ascending: true })
    .order('created_at', { ascending: true });

  if (error) throw error;

  return (data || []).map(mapProductRow);
}

async function countProductsForShop(
  supabaseAdmin,
  shopId
) {
  const { count, error } = await supabaseAdmin
    .from('vendor_products')
    .select(
      'id',
      {
        count: 'exact',
        head: true,
      }
    )
    .eq('shop_id', shopId);

  if (error) throw error;

  return count || 0;
}

async function createProduct(
  supabaseAdmin,
  shopId,
  body = {}
) {
  const payload = pickProductPayload(body);

  if (!payload.name_en) {
    return {
      error: 'Product name is required',
    };
  }

  if (payload.price == null) {
    return {
      error: 'Valid price is required',
    };
  }

  const total = await countProductsForShop(
    supabaseAdmin,
    shopId
  );

  if (total >= MAX_PRODUCTS_PER_SHOP) {
    return {
      error:
        `Maximum ${MAX_PRODUCTS_PER_SHOP} products per shop`,
    };
  }

  const row = {
    shop_id: shopId,

    name_en: payload.name_en,
    name_ar: payload.name_ar || '',

    description_en:
      payload.description_en || '',

    description_ar:
      payload.description_ar || '',

    price: payload.price,

    currency:
      payload.currency || 'ILS',

    image_url:
      payload.image_url || null,

    is_available:
  payload.is_available ?? true,

stock_quantity:
  payload.stock_quantity ?? 0,

max_per_order:
  payload.max_per_order ?? 10,

sort_order:
  payload.sort_order ?? total,

    updated_at: nowIso(),
  };

  const { data, error } = await supabaseAdmin
    .from('vendor_products')
    .insert(row)
    .select('*')
    .single();

  if (error) throw error;

  return {
    product: mapProductRow(data),
  };
}

async function updateProduct(
  supabaseAdmin,
  shopId,
  productId,
  body = {}
) {
  const payload = pickProductPayload(body);

  if (
    payload.name_en !== undefined &&
    !payload.name_en
  ) {
    return {
      error: 'Product name cannot be empty',
    };
  }

  payload.updated_at = nowIso();

  const { data, error } = await supabaseAdmin
    .from('vendor_products')
    .update(payload)
    .eq('id', productId)
    .eq('shop_id', shopId)
    .select('*')
    .maybeSingle();

  if (error) throw error;

  if (!data) {
    return {
      error: 'Product not found',
    };
  }

  return {
    product: mapProductRow(data),
  };
}

async function deleteProduct(
  supabaseAdmin,
  shopId,
  productId
) {
  const { data, error } = await supabaseAdmin
    .from('vendor_products')
    .delete()
    .eq('id', productId)
    .eq('shop_id', shopId)
    .select('id')
    .maybeSingle();

  if (error) throw error;

  if (!data) {
    return {
      error: 'Product not found',
    };
  }

  return {
    ok: true,
  };
}

async function loadPublicVendorShops(
  supabaseAdmin,
  destinationSlug = 'jericho-palestine'
) {
  const { data, error } = await supabaseAdmin
    .from('vendor_shops')
    .select(
      [
        'id',
        'name_en',
        'name_ar',
        'shop_type',
        'description_en',
        'description_ar',
        'latitude',
        'longitude',
        'city',
        'destination_slug',
        'cover_image_url',
        'opening_hours',
        'phone',
        'website_url',
      ].join(',')
    )
    .eq('status', 'approved')
    .eq('is_active', true)
    .not('latitude', 'is', null)
    .not('longitude', 'is', null)
    .eq('destination_slug', destinationSlug)
    .order('name_en', { ascending: true });

  if (error) {
    console.warn(
      'vendor_shops load warning:',
      error.message
    );

    return [];
  }

  return (data || []).map((row) => ({
    id: row.id,

    title: row.name_en,
    titleAr: row.name_ar || '',

    shopType: row.shop_type,

    typeLabel:
      shopTypeLabel(
        row.shop_type,
        false
      ),

    typeLabelAr:
      shopTypeLabel(
        row.shop_type,
        true
      ),

    description:
      row.description_en || '',

    descriptionAr:
      row.description_ar || '',

    lat: row.latitude,
    lng: row.longitude,

    coverImageUrl:
      row.cover_image_url || '',

    openingHours:
      row.opening_hours || '',

    phone:
      row.phone || '',

    websiteUrl:
      row.website_url || '',

    color: '#0D9488',
    markerKind: 'vendor_shop',
  }));
}

async function getPublicShopDetails(
  supabaseAdmin,
  shopId
) {
  const { data: shop, error } = await supabaseAdmin
    .from('vendor_shops')
    .select('*')
    .eq('id', shopId)
    .eq('status', 'approved')
    .eq('is_active', true)
    .maybeSingle();

  if (error) throw error;

  if (!shop) return null;

  const products =
    await listProductsForShop(
      supabaseAdmin,
      shop.id
    );

  return {
    shop: mapShopRow(shop),

    products:
      products.filter(
        (product) =>
          product.isAvailable
      ),
  };
}

async function listShopsForAdmin(
  supabaseAdmin,
  { status, destinationSlug } = {}
) {
  let query = supabaseAdmin
    .from('vendor_shops')
    .select(
  `
    *,
    profiles(
      full_name,
      email,
      phone
    ),
    vendor_verifications(
      status,
      phone_verified_at,
      submitted_at,
      admin_notes
    )
  `
)
    .order(
      'updated_at',
      { ascending: false }
    );

  if (destinationSlug) {
    query = query.eq('destination_slug', destinationSlug);
  }

  if (status === 'pending') {
  /*
   * Pending يحتوي:
   * 1. محل جديد ينتظر الموافقة.
   * 2. محل معتمد لديه تعديلات حساسة تنتظر الموافقة.
   */
  query = query.or(
    'status.eq.pending,has_pending_review.eq.true',
  );
} else if (status === 'approved') {
  /*
   * Approved يعرض فقط المحلات المعتمدة
   * التي لا يوجد عليها طلب تعديل معلق.
   */
  query = query
    .eq('status', 'approved')
    .eq('has_pending_review', false);
} else if (status) {
  /*
   * Rejected وSuspended.
   */
  query = query.eq('status', status);
}

  const { data, error } = await query;

  if (error) throw error;

  return (data || []).map((row) => {
  const owner =
    row.profiles || {};

  /*
   * Supabase may return the one-to-one relation
   * as an object or as an array depending on
   * the detected relationship.
   */
  const verificationRelation =
    row.vendor_verifications;

  const verification =
    Array.isArray(verificationRelation)
      ? verificationRelation[0] || null
      : verificationRelation || null;

  return {
    ...mapShopRow(
      row,
      { includePending: true }
    ),

    ownerName:
      owner.full_name || '',

    ownerEmail:
      owner.email || '',

    ownerPhone:
      owner.phone || '',

    verificationStatus:
      verification?.status ||
      (
        row.verification_required === false
          ? 'not_required'
          : 'not_started'
      ),

    phoneVerified:
      Boolean(
        verification?.phone_verified_at
      ),

    verificationSubmittedAt:
      verification?.submitted_at || null,

    verificationAdminNotes:
      verification?.admin_notes || '',
  };
});
}

async function approveShop(
  supabaseAdmin,
  shopId
) {
  const {
    data: existing,
    error: loadErr,
  } = await supabaseAdmin
    .from('vendor_shops')
    .select('*')
    .eq('id', shopId)
    .maybeSingle();

  if (loadErr) throw loadErr;

  if (!existing) {
    return {
      error: 'Shop not found',
    };
  }

  const patch = {
    status: 'approved',
    rejection_reason: null,
    is_active: true,
    commission_rate: 0.10,
    updated_at: nowIso(),
  };

  if (
    existing.has_pending_review &&
    existing.pending_changes
  ) {
    const pending =
      existing.pending_changes;

    for (
      const field
      of SENSITIVE_SHOP_FIELDS
    ) {
      if (
        pending[field] !== undefined
      ) {
        patch[field] =
          pending[field];
      }
    }

    patch.has_pending_review = false;
    patch.pending_changes = null;
  }

  const { data, error } = await supabaseAdmin
    .from('vendor_shops')
    .update(patch)
    .eq('id', shopId)
    .select('*')
    .single();

  if (error) throw error;

  return {
    shop: mapShopRow(
      data,
      { includePending: true }
    ),
  };
}

async function rejectShop(
  supabaseAdmin,
  shopId,
  reason
) {
  const text =
    String(reason || '').trim();

  if (!text) {
    return {
      error:
        'Rejection reason is required',
    };
  }

  const {
    data: existing,
    error: loadErr,
  } = await supabaseAdmin
    .from('vendor_shops')
    .select('*')
    .eq('id', shopId)
    .maybeSingle();

  if (loadErr) throw loadErr;

  if (!existing) {
    return {
      error: 'Shop not found',
    };
  }




/*
 * Existing shops created before the verification
 * system have verification_required = false,
 * so they continue working normally.
 *
 * New shops cannot be approved until their
 * verification documents are approved.
 */
if (
  existing.verification_required !== false
) {
  const {
    data: verification,
    error: verificationError,
  } = await supabaseAdmin
    .from('vendor_verifications')
    .select('status')
    .eq('shop_id', shopId)
    .maybeSingle();

  if (verificationError) {
    throw verificationError;
  }

  if (!verification) {
    return {
      error:
        'Vendor verification has not been started',
    };
  }

  if (
    verification.status !== 'approved'
  ) {
    const statusMessages = {
      draft:
        'Vendor verification is incomplete',

      submitted:
        'Vendor verification is still under admin review',

      needs_changes:
        'Vendor verification requires changes from the vendor',

      rejected:
        'Vendor verification was rejected',
    };

    return {
      error:
        statusMessages[
          verification.status
        ] ||
        'Vendor verification must be approved first',
    };
  }
}


  const patch = {
    rejection_reason: text,
    updated_at: nowIso(),
  };

  /*
 * إذا كان المحل معتمدًا والتعديل فقط هو المعلّق،
 * نرفض التعديل ونبقي المحل معتمدًا.
 */
if (
  existing.status === 'approved' &&
  existing.has_pending_review
) {
  patch.has_pending_review = false;
  patch.pending_changes = null;
} else {
  /*
   * محل جديد أو محل مرفوض تمت إعادة إرساله:
   * رفضه يعيده إلى حالة rejected.
   */
  patch.status = 'rejected';
  patch.has_pending_review = false;
  patch.pending_changes = null;
}

  const { data, error } = await supabaseAdmin
    .from('vendor_shops')
    .update(patch)
    .eq('id', shopId)
    .select('*')
    .single();

  if (error) throw error;

  return {
    shop: mapShopRow(
      data,
      { includePending: true }
    ),
  };
}

async function suspendShop(
  supabaseAdmin,
  shopId,
  suspended = true
) {
  const patch = {
    status:
      suspended
        ? 'suspended'
        : 'approved',

    updated_at: nowIso(),
  };

  const { data, error } = await supabaseAdmin
    .from('vendor_shops')
    .update(patch)
    .eq('id', shopId)
    .select('*')
    .single();

  if (error) throw error;

  if (!data) {
    return {
      error: 'Shop not found',
    };
  }

  return {
    shop: mapShopRow(
      data,
      { includePending: true }
    ),
  };
}

async function adminUpdateShop(
  supabaseAdmin,
  shopId,
  body = {}
) {
  const updates = pickShopPayload(body);
  updates.updated_at = nowIso();

  const { data, error } = await supabaseAdmin
    .from('vendor_shops')
    .update(updates)
    .eq('id', shopId)
    .select('*')
    .single();

  if (error) throw error;

  if (!data) {
    return {
      error: 'Shop not found',
    };
  }

  return {
    shop: mapShopRow(
      data,
      { includePending: true }
    ),
  };
}

async function deleteShop(
  supabaseAdmin,
  shopId
) {
  const { error } = await supabaseAdmin
    .from('vendor_shops')
    .delete()
    .eq('id', shopId);

  if (error) throw error;

  return {
    ok: true,
  };
}

async function countPendingShops(
  supabaseAdmin
) {
  const { count, error } = await supabaseAdmin
    .from('vendor_shops')
    .select(
      'id',
      {
        count: 'exact',
        head: true,
      }
    )
    .or(
      'status.eq.pending,has_pending_review.eq.true'
    );

  if (error) {
    return 0;
  }

  return count || 0;
}

module.exports = {
  VENDOR_SHOP_TYPES,
  VENDOR_SHOP_TYPE_LABELS,
  MAX_PRODUCTS_PER_SHOP,

  mapShopRow,
  mapProductRow,

  createShopForOwner,
  getShopByOwnerId,
  updateShopByOwner,

  listProductsForShop,
  createProduct,
  updateProduct,
  deleteProduct,

  loadPublicVendorShops,
  getPublicShopDetails,

  listShopsForAdmin,
  approveShop,
  rejectShop,
  suspendShop,
  adminUpdateShop,
  deleteShop,

  countPendingShops,
  shopTypeLabel,
};