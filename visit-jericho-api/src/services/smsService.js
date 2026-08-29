function text(value) {
  return String(value ?? '').trim();
}

function normalizePhone(value) {
  return text(value).replace(/[^0-9+]/g, '');
}

function maskPhone(phone) {
  const normalized = normalizePhone(phone);

  if (normalized.length <= 4) {
    return normalized;
  }

  return (
    '*'.repeat(normalized.length - 4) +
    normalized.slice(-4)
  );
}

/*
 * Current supported mode:
 *
 * development:
 * The OTP is printed in the Backend terminal.
 *
 * Later, a real SMS provider can be connected here
 * without changing the OTP routes or database logic.
 */
async function sendSms({
  phone,
  message,
  developmentCode,
}) {
  const normalizedPhone =
    normalizePhone(phone);

  if (!normalizedPhone) {
    throw new Error(
      'A valid phone number is required',
    );
  }

  const mode = text(
    process.env.SMS_MODE || 'development',
  ).toLowerCase();

  if (mode === 'development') {
    console.log('');
    console.log(
      '========================================',
    );
    console.log(
      'VENDOR PHONE VERIFICATION - DEVELOPMENT',
    );
    console.log(
      `Phone: ${maskPhone(normalizedPhone)}`,
    );
    console.log(
      `OTP code: ${developmentCode}`,
    );
    console.log(
      `Message: ${message}`,
    );
    console.log(
      '========================================',
    );
    console.log('');

    return {
      success: true,
      provider: 'development-console',
      messageId: null,
    };
  }

  throw new Error(
    'A real SMS provider has not been configured',
  );
}

async function sendVendorVerificationCode({
  phone,
  code,
  expiresInMinutes,
}) {
  const message =
    `Your vendor verification code is ${code}. ` +
    `It expires in ${expiresInMinutes} minutes.`;

  return sendSms({
    phone,
    message,
    developmentCode: code,
  });
}

module.exports = {
  normalizePhone,
  sendSms,
  sendVendorVerificationCode,
};