const crypto = require('crypto');

const {
  normalizePhone,
  sendVendorVerificationCode,
} = require('./smsService');

const {
  getOwnerShop,
  markPhoneVerified,
} = require('./vendorVerificationService');

const DEFAULT_EXPIRY_MINUTES = 5;
const DEFAULT_RESEND_SECONDS = 60;
const DEFAULT_MAX_REQUESTS_PER_HOUR = 5;
const MAX_ATTEMPTS = 5;

function text(value) {
  return String(value ?? '').trim();
}

function nowIso() {
  return new Date().toISOString();
}

function positiveInteger(value, fallback) {
  const parsed = Number.parseInt(
    String(value ?? ''),
    10,
  );

  if (
    !Number.isFinite(parsed) ||
    parsed <= 0
  ) {
    return fallback;
  }

  return parsed;
}

function expiryMinutes() {
  return positiveInteger(
    process.env
      .VENDOR_PHONE_OTP_EXPIRY_MINUTES,
    DEFAULT_EXPIRY_MINUTES,
  );
}

function resendSeconds() {
  return positiveInteger(
    process.env
      .VENDOR_PHONE_OTP_RESEND_SECONDS,
    DEFAULT_RESEND_SECONDS,
  );
}

function maxRequestsPerHour() {
  return positiveInteger(
    process.env
      .VENDOR_PHONE_OTP_MAX_PER_HOUR,
    DEFAULT_MAX_REQUESTS_PER_HOUR,
  );
}

function otpHashSecret() {
  /*
   * A separate OTP secret can be added later.
   * For now, the existing vendor verification
   * secret is used as a safe fallback.
   */
  const secret = text(
    process.env
      .VENDOR_PHONE_OTP_HASH_SECRET ||
      process.env
        .VENDOR_VERIFICATION_HASH_SECRET,
  );

  if (!secret) {
    throw new Error(
      'VENDOR_VERIFICATION_HASH_SECRET is not configured',
    );
  }

  return secret;
}

function validatePhone(phone) {
  const normalized =
    normalizePhone(phone);

  const digits =
    normalized.replace(/\D/g, '');

  if (
    digits.length < 8 ||
    digits.length > 15
  ) {
    return {
      error:
        'Enter a valid phone number',
    };
  }

  return {
    phone: normalized,
  };
}

function generateOtpCode() {
  return crypto
    .randomInt(0, 1000000)
    .toString()
    .padStart(6, '0');
}

function hashOtp({
  shopId,
  phone,
  code,
}) {
  const value = [
    'vendor-phone-otp',
    shopId,
    phone,
    code,
  ].join(':');

  return crypto
    .createHmac(
      'sha256',
      otpHashSecret(),
    )
    .update(value)
    .digest('hex');
}

function hashesMatch(
  expectedHash,
  actualHash,
) {
  try {
    const expected = Buffer.from(
      String(expectedHash || ''),
      'hex',
    );

    const actual = Buffer.from(
      String(actualHash || ''),
      'hex',
    );

    if (
      expected.length === 0 ||
      expected.length !== actual.length
    ) {
      return false;
    }

    return crypto.timingSafeEqual(
      expected,
      actual,
    );
  } catch (_) {
    return false;
  }
}

function maskPhone(phone) {
  const normalized =
    normalizePhone(phone);

  if (normalized.length <= 4) {
    return normalized;
  }

  return (
    '*'.repeat(
      normalized.length - 4,
    ) +
    normalized.slice(-4)
  );
}

async function getLatestOtp(
  supabaseAdmin,
  shopId,
  phone,
) {
  const { data, error } =
    await supabaseAdmin
      .from('vendor_phone_otps')
      .select('*')
      .eq('shop_id', shopId)
      .eq('phone', phone)
      .is('consumed_at', null)
      .order(
        'created_at',
        {
          ascending: false,
        },
      )
      .limit(1)
      .maybeSingle();

  if (error) {
    throw error;
  }

  return data || null;
}

async function checkRequestLimits(
  supabaseAdmin,
  ownerProfileId,
  shopId,
) {
  const {
    data: latest,
    error: latestError,
  } = await supabaseAdmin
    .from('vendor_phone_otps')
    .select('created_at')
    .eq('shop_id', shopId)
    .order(
      'created_at',
      {
        ascending: false,
      },
    )
    .limit(1)
    .maybeSingle();

  if (latestError) {
    throw latestError;
  }

  if (latest?.created_at) {
    const createdAt =
      new Date(
        latest.created_at,
      ).getTime();

    const elapsedSeconds =
      Math.floor(
        (
          Date.now() -
          createdAt
        ) / 1000,
      );

    const waitSeconds =
      resendSeconds() -
      elapsedSeconds;

    if (waitSeconds > 0) {
      return {
        error:
          `Wait ${waitSeconds} seconds before requesting another code`,
      };
    }
  }

  const oneHourAgo =
    new Date(
      Date.now() -
      60 * 60 * 1000,
    ).toISOString();

  const {
    count,
    error: countError,
  } = await supabaseAdmin
    .from('vendor_phone_otps')
    .select(
      'id',
      {
        count: 'exact',
        head: true,
      },
    )
    .eq(
      'owner_profile_id',
      ownerProfileId,
    )
    .gte(
      'created_at',
      oneHourAgo,
    );

  if (countError) {
    throw countError;
  }

  if (
    Number(count || 0) >=
    maxRequestsPerHour()
  ) {
    return {
      error:
        'Too many verification codes were requested. Try again later.',
    };
  }

  return {
    allowed: true,
  };
}

async function consumePreviousCodes(
  supabaseAdmin,
  shopId,
) {
  const { error } =
    await supabaseAdmin
      .from('vendor_phone_otps')
      .update({
        consumed_at: nowIso(),
      })
      .eq('shop_id', shopId)
      .is('consumed_at', null);

  if (error) {
    throw error;
  }
}

async function requestVendorPhoneOtp(
  supabaseAdmin,
  ownerProfileId,
  requestedPhone,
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

  const shopPhoneResult =
    validatePhone(shop.phone);

  if (shopPhoneResult.error) {
    return {
      error:
        'Add a valid phone number to your shop first',
    };
  }

  /*
   * The request may include the phone,
   * but it must match the shop phone.
   */
  if (
    requestedPhone !== undefined &&
    requestedPhone !== null &&
    text(requestedPhone) !== ''
  ) {
    const requestedPhoneResult =
      validatePhone(requestedPhone);

    if (requestedPhoneResult.error) {
      return {
        error:
          requestedPhoneResult.error,
      };
    }

    if (
      requestedPhoneResult.phone !==
      shopPhoneResult.phone
    ) {
      return {
        error:
          'The phone number must match the shop phone number',
      };
    }
  }

  const phone =
    shopPhoneResult.phone;

  const limitResult =
    await checkRequestLimits(
      supabaseAdmin,
      ownerProfileId,
      shop.id,
    );

  if (limitResult.error) {
    return {
      error: limitResult.error,
    };
  }

  const code =
    generateOtpCode();

  const minutes =
    expiryMinutes();

  const expiresAt =
    new Date(
      Date.now() +
      minutes * 60 * 1000,
    ).toISOString();

  const codeHash =
    hashOtp({
      shopId: shop.id,
      phone,
      code,
    });

  /*
   * Invalidate previous unused codes.
   */
  await consumePreviousCodes(
    supabaseAdmin,
    shop.id,
  );

  const {
    data: otpRow,
    error: insertError,
  } = await supabaseAdmin
    .from('vendor_phone_otps')
    .insert({
      shop_id:
        shop.id,

      owner_profile_id:
        ownerProfileId,

      phone,

      code_hash:
        codeHash,

      expires_at:
        expiresAt,

      attempts: 0,
    })
    .select(
      'id,phone,expires_at,created_at',
    )
    .single();

  if (insertError) {
    throw insertError;
  }

  try {
    await sendVendorVerificationCode({
      phone,
      code,
      expiresInMinutes:
        minutes,
    });
  } catch (sendError) {
    /*
     * Remove the OTP when sending fails,
     * so the user can request another one.
     */
    await supabaseAdmin
      .from('vendor_phone_otps')
      .delete()
      .eq('id', otpRow.id);

    throw sendError;
  }

  return {
    success: true,

    maskedPhone:
      maskPhone(phone),

    expiresAt:
      otpRow.expires_at,

    resendAfterSeconds:
      resendSeconds(),

    message:
      'Verification code sent',
  };
}

async function registerWrongAttempt(
  supabaseAdmin,
  otpRow,
) {
  const nextAttempts =
    Math.min(
      Number(
        otpRow.attempts || 0,
      ) + 1,
      MAX_ATTEMPTS,
    );

  const patch = {
    attempts: nextAttempts,
  };

  if (
    nextAttempts >=
    MAX_ATTEMPTS
  ) {
    patch.consumed_at =
      nowIso();
  }

  const { error } =
    await supabaseAdmin
      .from('vendor_phone_otps')
      .update(patch)
      .eq('id', otpRow.id);

  if (error) {
    throw error;
  }

  return {
    attempts:
      nextAttempts,

    attemptsRemaining:
      Math.max(
        0,
        MAX_ATTEMPTS -
          nextAttempts,
      ),
  };
}

async function confirmVendorPhoneOtp(
  supabaseAdmin,
  ownerProfileId,
  codeValue,
) {
  const code =
    text(codeValue);

  if (!/^\d{6}$/.test(code)) {
    return {
      error:
        'Enter the 6-digit verification code',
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

  const shopPhoneResult =
    validatePhone(shop.phone);

  if (shopPhoneResult.error) {
    return {
      error:
        'Add a valid phone number to your shop first',
    };
  }

  const phone =
    shopPhoneResult.phone;

  const otpRow =
    await getLatestOtp(
      supabaseAdmin,
      shop.id,
      phone,
    );

  if (!otpRow) {
    return {
      error:
        'No active verification code was found. Request a new code.',
    };
  }

  if (
    Number(
      otpRow.attempts || 0,
    ) >= MAX_ATTEMPTS
  ) {
    return {
      error:
        'Too many incorrect attempts. Request a new code.',
    };
  }

  const expiresAt =
    new Date(
      otpRow.expires_at,
    ).getTime();

  if (
    !Number.isFinite(
      expiresAt,
    ) ||
    expiresAt <= Date.now()
  ) {
    await supabaseAdmin
      .from('vendor_phone_otps')
      .update({
        consumed_at:
          nowIso(),
      })
      .eq('id', otpRow.id);

    return {
      error:
        'The verification code has expired. Request a new code.',
    };
  }

  const submittedHash =
    hashOtp({
      shopId:
        shop.id,

      phone,

      code,
    });

  if (
    !hashesMatch(
      otpRow.code_hash,
      submittedHash,
    )
  ) {
    const attempt =
      await registerWrongAttempt(
        supabaseAdmin,
        otpRow,
      );

    if (
      attempt.attemptsRemaining === 0
    ) {
      return {
        error:
          'Too many incorrect attempts. Request a new code.',
        attemptsRemaining: 0,
      };
    }

    return {
      error:
        'Incorrect verification code',
      attemptsRemaining:
        attempt.attemptsRemaining,
    };
  }

  /*
   * Save the verified phone in
   * vendor_verifications.
   */
  const verificationResult =
    await markPhoneVerified(
      supabaseAdmin,
      ownerProfileId,
      phone,
    );

  if (
    verificationResult.error
  ) {
    return {
      error:
        verificationResult.error,
    };
  }

  /*
   * Consume the OTP after verification succeeds.
   */
  const {
    error: consumeError,
  } = await supabaseAdmin
    .from('vendor_phone_otps')
    .update({
      consumed_at:
        nowIso(),
    })
    .eq('id', otpRow.id);

  if (consumeError) {
    throw consumeError;
  }

  return {
    success: true,

    maskedPhone:
      maskPhone(phone),

    phoneVerifiedAt:
      verificationResult
        .verification
        ?.phoneVerifiedAt ||
      nowIso(),

    verification:
      verificationResult
        .verification,

    message:
      'Phone number verified successfully',
  };
}

module.exports = {
  requestVendorPhoneOtp,
  confirmVendorPhoneOtp,
};