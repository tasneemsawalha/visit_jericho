const crypto = require('crypto');

function nowIso() {
  return new Date().toISOString();
}

function text(value) {
  return String(value ?? '').trim();
}

function normalizePhone(value) {
  return text(value).replace(/[^0-9+]/g, '');
}

function normalizeNationalId(value) {
  return text(value).replace(/\s+/g, '');
}

function nationalIdParts(value) {
  const normalized = normalizeNationalId(value);

  if (normalized.length < 4 || normalized.length > 64) {
    return {
      error:
        'National ID must contain between 4 and 64 characters',
    };
  }

  const secret = text(
    process.env.VENDOR_VERIFICATION_HASH_SECRET,
  );

  if (!secret) {
    return {
      error:
        'VENDOR_VERIFICATION_HASH_SECRET is not configured on the server',
    };
  }

  return {
    last4: normalized.slice(-4),

    hash: crypto
      .createHmac('sha256', secret)
      .update(normalized)
      .digest('hex'),
  };
}

function mapVerificationRow(
  row,
  { includePrivatePaths = false } = {},
) {
  if (!row) {
    return null;
  }

  const result = {
    id: row.id,
    shopId: row.shop_id,
    ownerProfileId: row.owner_profile_id,

    nationalIdLast4:
      row.national_id_last4 || '',

    businessLicenseNumber:
      row.business_license_number || '',

    verifiedPhone:
      row.verified_phone || '',

    phoneVerifiedAt:
      row.phone_verified_at || null,

    status: row.status || 'draft',

    adminNotes:
      row.admin_notes || '',

    hasIdentityDocument:
      Boolean(row.id_document_path),

    hasBusinessLicense:
      Boolean(row.business_license_path),

    submittedAt:
      row.submitted_at || null,

    reviewedAt:
      row.reviewed_at || null,

    reviewedBy:
      row.reviewed_by || null,

    createdAt:
      row.created_at,

    updatedAt:
      row.updated_at,
  };

  if (includePrivatePaths) {
    result.idDocumentPath =
      row.id_document_path || null;

    result.businessLicensePath =
      row.business_license_path || null;
  }

  return result;
}

function mapShopVerificationRequirements(shop) {
  if (!shop) {
    return null;
  }

  return {
    id: shop.id,
    status: shop.status,

    verificationRequired:
      shop.verification_required !== false,

    phone: shop.phone || '',

    coverImageUrl:
      shop.cover_image_url || '',

    latitude: shop.latitude,
    longitude: shop.longitude,

    hasLocation:
      shop.latitude != null &&
      shop.longitude != null,

    hasStorefrontPhoto:
      Boolean(shop.cover_image_url),
  };
}

async function getOwnerShop(
  supabaseAdmin,
  ownerProfileId,
) {
  const { data, error } = await supabaseAdmin
    .from('vendor_shops')
    .select(
      [
        'id',
        'owner_profile_id',
        'status',
        'verification_required',
        'phone',
        'cover_image_url',
        'latitude',
        'longitude',
      ].join(','),
    )
    .eq('owner_profile_id', ownerProfileId)
    .maybeSingle();

  if (error) {
    throw error;
  }

  return data || null;
}

async function getVerificationRowByShopId(
  supabaseAdmin,
  shopId,
) {
  const { data, error } = await supabaseAdmin
    .from('vendor_verifications')
    .select('*')
    .eq('shop_id', shopId)
    .maybeSingle();

  if (error) {
    throw error;
  }

  return data || null;
}

function isEditableStatus(status) {
  return [
    'draft',
    'needs_changes',
    'rejected',
  ].includes(status);
}

function editableError(row) {
  if (!row) {
    return null;
  }

  if (row.status === 'submitted') {
    return (
      'Verification is already under admin review'
    );
  }

  if (row.status === 'approved') {
    return (
      'Approved verification cannot be edited'
    );
  }

  if (!isEditableStatus(row.status)) {
    return (
      'Verification cannot be edited in its current status'
    );
  }

  return null;
}

function draftReviewReset(existing) {
  if (
    !existing ||
    ![
      'needs_changes',
      'rejected',
    ].includes(existing.status)
  ) {
    return {};
  }

  return {
    status: 'draft',
    submitted_at: null,
    reviewed_at: null,
    reviewed_by: null,
  };
}

async function getVerificationForVendor(
  supabaseAdmin,
  ownerProfileId,
) {
  const shop = await getOwnerShop(
    supabaseAdmin,
    ownerProfileId,
  );

  if (!shop) {
    return {
      error:
        'Shop not found. Complete your shop profile first.',
    };
  }

  const verification =
    await getVerificationRowByShopId(
      supabaseAdmin,
      shop.id,
    );

  return {
    shop:
      mapShopVerificationRequirements(shop),

    verification:
      mapVerificationRow(verification),
  };
}

async function saveVerificationDraft(
  supabaseAdmin,
  ownerProfileId,
  body = {},
) {
  const shop = await getOwnerShop(
    supabaseAdmin,
    ownerProfileId,
  );

  if (!shop) {
    return {
      error:
        'Shop not found. Complete your shop profile first.',
    };
  }

  const existing =
    await getVerificationRowByShopId(
      supabaseAdmin,
      shop.id,
    );

  const statusError = editableError(existing);

  if (statusError) {
    return {
      error: statusError,
    };
  }

  const patch = {
    shop_id: shop.id,
    owner_profile_id: ownerProfileId,
    updated_at: nowIso(),
    ...draftReviewReset(existing),
  };

  const nationalIdWasProvided =
    body.nationalId !== undefined ||
    body.national_id !== undefined;

  if (nationalIdWasProvided) {
    const parts = nationalIdParts(
      body.nationalId ??
        body.national_id,
    );

    if (parts.error) {
      return {
        error: parts.error,
      };
    }

    patch.national_id_last4 =
      parts.last4;

    patch.national_id_hash =
      parts.hash;
  }

  const licenseWasProvided =
    body.businessLicenseNumber !== undefined ||
    body.business_license_number !== undefined;

  if (licenseWasProvided) {
    patch.business_license_number =
      text(
        body.businessLicenseNumber ??
          body.business_license_number,
      ) || null;
  }

  let query;

  if (existing) {
    query = supabaseAdmin
      .from('vendor_verifications')
      .update(patch)
      .eq('id', existing.id);
  } else {
    patch.status = 'draft';

    query = supabaseAdmin
      .from('vendor_verifications')
      .insert(patch);
  }

  const { data, error } = await query
    .select('*')
    .single();

  if (error) {
    throw error;
  }

  return {
    verification:
      mapVerificationRow(data),
  };
}

async function saveUploadedDocumentPaths(
  supabaseAdmin,
  ownerProfileId,
  {
    identityDocumentPath,
    businessLicensePath,
  } = {},
) {
  if (
    !identityDocumentPath &&
    !businessLicensePath
  ) {
    return {
      error:
        'At least one document is required',
    };
  }

  const shop = await getOwnerShop(
    supabaseAdmin,
    ownerProfileId,
  );

  if (!shop) {
    return {
      error:
        'Shop not found. Complete your shop profile first.',
    };
  }

  const existing =
    await getVerificationRowByShopId(
      supabaseAdmin,
      shop.id,
    );

  const statusError = editableError(existing);

  if (statusError) {
    return {
      error: statusError,
    };
  }

  const patch = {
    shop_id: shop.id,
    owner_profile_id: ownerProfileId,
    updated_at: nowIso(),
    ...draftReviewReset(existing),
  };

  if (identityDocumentPath) {
    patch.id_document_path =
      identityDocumentPath;
  }

  if (businessLicensePath) {
    patch.business_license_path =
      businessLicensePath;
  }

  let query;

  if (existing) {
    query = supabaseAdmin
      .from('vendor_verifications')
      .update(patch)
      .eq('id', existing.id);
  } else {
    patch.status = 'draft';

    query = supabaseAdmin
      .from('vendor_verifications')
      .insert(patch);
  }

  const { data, error } = await query
    .select('*')
    .single();

  if (error) {
    throw error;
  }

  return {
    verification:
      mapVerificationRow(data),

    previousDocumentPaths: {
      identityDocumentPath:
        existing?.id_document_path || null,

      businessLicensePath:
        existing?.business_license_path || null,
    },
  };
}

async function markPhoneVerified(
  supabaseAdmin,
  ownerProfileId,
  phone,
) {
  const normalizedPhone =
    normalizePhone(phone);

  if (!normalizedPhone) {
    return {
      error:
        'Valid phone number is required',
    };
  }

  const shop = await getOwnerShop(
    supabaseAdmin,
    ownerProfileId,
  );

  if (!shop) {
    return {
      error:
        'Shop not found. Complete your shop profile first.',
    };
  }

  const existing =
    await getVerificationRowByShopId(
      supabaseAdmin,
      shop.id,
    );

  const statusError = editableError(existing);

  if (statusError) {
    return {
      error: statusError,
    };
  }

  const patch = {
    shop_id: shop.id,
    owner_profile_id: ownerProfileId,

    verified_phone:
      normalizedPhone,

    phone_verified_at:
      nowIso(),

    updated_at:
      nowIso(),

    ...draftReviewReset(existing),
  };

  let query;

  if (existing) {
    query = supabaseAdmin
      .from('vendor_verifications')
      .update(patch)
      .eq('id', existing.id);
  } else {
    patch.status = 'draft';

    query = supabaseAdmin
      .from('vendor_verifications')
      .insert(patch);
  }

  const { data, error } = await query
    .select('*')
    .single();

  if (error) {
    throw error;
  }

  return {
    verification:
      mapVerificationRow(data),
  };
}

async function submitVerification(
  supabaseAdmin,
  ownerProfileId,
) {
  const shop = await getOwnerShop(
    supabaseAdmin,
    ownerProfileId,
  );

  if (!shop) {
    return {
      error:
        'Shop not found. Complete your shop profile first.',
    };
  }

  const verification =
    await getVerificationRowByShopId(
      supabaseAdmin,
      shop.id,
    );

  if (!verification) {
    return {
      error:
        'Complete the vendor verification form first',
    };
  }

  if (verification.status === 'submitted') {
    return {
      verification:
        mapVerificationRow(verification),
    };
  }

  if (verification.status === 'approved') {
    return {
      error:
        'Verification is already approved',
    };
  }

  if (
    !isEditableStatus(
      verification.status,
    )
  ) {
    return {
      error:
        'Verification cannot be submitted in its current status',
    };
  }

  if (!verification.national_id_hash) {
    return {
      error:
        'National ID is required',
    };
  }

  if (!verification.id_document_path) {
    return {
      error:
        'Identity document is required',
    };
  }

  if (
    !verification.business_license_number
  ) {
    return {
      error:
        'Business license number is required',
    };
  }

  if (
    !verification.business_license_path
  ) {
    return {
      error:
        'Business license document is required',
    };
  }

 

  if (
    shop.latitude == null ||
    shop.longitude == null
  ) {
    return {
      error:
        'Shop location is required',
    };
  }

  if (!shop.cover_image_url) {
    return {
      error:
        'Storefront photo is required',
    };
  }

  const { data, error } =
    await supabaseAdmin
      .from('vendor_verifications')
      .update({
        status: 'submitted',
        admin_notes: null,
        submitted_at: nowIso(),
        reviewed_at: null,
        reviewed_by: null,
        updated_at: nowIso(),
      })
      .eq('id', verification.id)
      .select('*')
      .single();

  if (error) {
    throw error;
  }

  return {
    verification:
      mapVerificationRow(data),
  };
}

async function getVerificationForAdmin(
  supabaseAdmin,
  shopId,
) {
  const {
    data: shop,
    error: shopError,
  } = await supabaseAdmin
    .from('vendor_shops')
    .select(
      [
        'id',
        'owner_profile_id',
        'name_en',
        'name_ar',
        'status',
        'verification_required',
        'phone',
        'cover_image_url',
        'latitude',
        'longitude',
      ].join(','),
    )
    .eq('id', shopId)
    .maybeSingle();

  if (shopError) {
    throw shopError;
  }

  if (!shop) {
    return {
      error: 'Shop not found',
    };
  }

  const {
    data: owner,
    error: ownerError,
  } = await supabaseAdmin
    .from('profiles')
    .select(
      'id,full_name,email,phone',
    )
    .eq(
      'id',
      shop.owner_profile_id,
    )
    .maybeSingle();

  if (ownerError) {
    throw ownerError;
  }

  const verification =
    await getVerificationRowByShopId(
      supabaseAdmin,
      shop.id,
    );

  return {
    shop: {
      ...mapShopVerificationRequirements(
        shop,
      ),

      nameEn:
        shop.name_en || '',

      nameAr:
        shop.name_ar || '',
    },

    owner: owner
      ? {
          id: owner.id,

          fullName:
            owner.full_name || '',

          email:
            owner.email || '',

          phone:
            owner.phone || '',
        }
      : null,

    verification:
      mapVerificationRow(
        verification,
        {
          includePrivatePaths: true,
        },
      ),
  };
}

async function reviewVerification(
  supabaseAdmin,
  shopId,
  adminProfileId,
  body = {},
) {
  const status = text(
    body.status,
  ).toLowerCase();

  const notes = text(
    body.notes ??
      body.adminNotes,
  );

  if (
    ![
      'approved',
      'needs_changes',
      'rejected',
    ].includes(status)
  ) {
    return {
      error:
        'Status must be approved, needs_changes, or rejected',
    };
  }

  if (
    [
      'needs_changes',
      'rejected',
    ].includes(status) &&
    !notes
  ) {
    return {
      error:
        'Admin notes are required when requesting changes or rejecting verification',
    };
  }

  const verification =
    await getVerificationRowByShopId(
      supabaseAdmin,
      shopId,
    );

  if (!verification) {
    return {
      error:
        'Vendor verification not found',
    };
  }

  if (
    verification.status !== 'submitted' &&
    !(
      verification.status ===
        'approved' &&
      status === 'approved'
    )
  ) {
    return {
      error:
        'Only submitted verification applications can be reviewed',
    };
  }

  const { data, error } =
    await supabaseAdmin
      .from('vendor_verifications')
      .update({
        status,
        admin_notes:
          notes || null,

        reviewed_at:
          nowIso(),

        reviewed_by:
          adminProfileId,

        updated_at:
          nowIso(),
      })
      .eq('id', verification.id)
      .select('*')
      .single();

  if (error) {
    throw error;
  }

  return {
    verification:
      mapVerificationRow(data),
  };
}

module.exports = {
  mapVerificationRow,

  getOwnerShop,

  getVerificationRowByShopId,

  getVerificationForVendor,

  saveVerificationDraft,

  saveUploadedDocumentPaths,

  markPhoneVerified,

  submitVerification,

  getVerificationForAdmin,

  reviewVerification,
};