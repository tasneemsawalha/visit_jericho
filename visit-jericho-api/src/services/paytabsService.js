const DEFAULT_API_URL =
  'https://secure-global.paytabs.com';

function getPayTabsConfig() {
  const profileId = Number(
    process.env.PAYTABS_PROFILE_ID,
  );

  const serverKey =
    process.env.PAYTABS_SERVER_KEY?.trim();

  const apiUrl = (
    process.env.PAYTABS_API_URL ||
    DEFAULT_API_URL
  ).replace(/\/+$/, '');

  if (
    !Number.isInteger(profileId) ||
    profileId <= 0
  ) {
    throw new Error(
      'PAYTABS_PROFILE_ID is missing or invalid',
    );
  }

  if (!serverKey) {
    throw new Error(
      'PAYTABS_SERVER_KEY is missing',
    );
  }

  return {
    profileId,
    serverKey,
    apiUrl,
  };
}

async function sendPayTabsRequest(
  path,
  payload,
) {
  const {
    serverKey,
    apiUrl,
  } = getPayTabsConfig();

  const response = await fetch(
    `${apiUrl}${path}`,
    {
      method: 'POST',
      headers: {
        Authorization: serverKey,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify(payload),
    },
  );

  const rawText = await response.text();

  let data;

  try {
    data = rawText
      ? JSON.parse(rawText)
      : {};
  } catch (_) {
    data = {
      message:
        rawText ||
        'Invalid response from PayTabs',
    };
  }

  if (!response.ok) {
    const message =
      data?.message ||
      data?.error ||
      `PayTabs request failed (${response.status})`;

    const error = new Error(message);

    error.statusCode = response.status;
    error.paytabsResponse = data;

    throw error;
  }

  return data;
}

function buildCustomerDetails(
  customer = {},
) {
  const details = {};

  const name =
    customer.name?.toString().trim();

  const email =
    customer.email?.toString().trim();

  const phone =
    customer.phone?.toString().trim();

  const address =
    customer.address?.toString().trim();

  const city =
    customer.city?.toString().trim();

  const country =
    customer.country?.toString().trim();

  if (name) {
    details.name = name;
  }

  if (email) {
    details.email = email;
  }

  if (phone) {
    details.phone = phone;
  }

  if (address) {
    details.street1 = address;
  }

  if (city) {
    details.city = city;
  }

  if (country) {
    details.country = country;
  }

  return details;
}

async function createHostedPayment({
  orderId,
  orderNumber,
  amount,
  currency = 'ILS',
  description,
  callbackUrl,
  returnUrl,
  customer,
}) {
  const {
    profileId,
  } = getPayTabsConfig();

  const normalizedAmount =
    Number(amount);

  if (
    !orderId ||
    !Number.isFinite(normalizedAmount) ||
    normalizedAmount <= 0
  ) {
    throw new Error(
      'Invalid PayTabs payment information',
    );
  }

  if (!callbackUrl || !returnUrl) {
    throw new Error(
      'PayTabs callback and return URLs are required',
    );
  }

  const customerDetails =
    buildCustomerDetails(customer);

  const payload = {
    profile_id: profileId,
    tran_type: 'sale',
    tran_class: 'ecom',

    cart_id: orderId.toString(),

    cart_description:
      description ||
      `Tourism app order #${orderNumber || orderId}`,

    cart_currency:
      currency.toString().toUpperCase(),

    cart_amount:
      Number(normalizedAmount.toFixed(2)),

    callback: callbackUrl,
    return: returnUrl,

    hide_shipping: true,
  };

  if (
    Object.keys(customerDetails).length > 0
  ) {
    payload.customer_details =
      customerDetails;
  }

  const result =
    await sendPayTabsRequest(
      '/payment/request',
      payload,
    );

  return {
    transactionReference:
      result.tran_ref || null,

    redirectUrl:
      result.redirect_url || null,

    responseStatus:
      result.payment_result
        ?.response_status || null,

    responseCode:
      result.payment_result
        ?.response_code || null,

    responseMessage:
      result.payment_result
        ?.response_message || null,

    raw: result,
  };
}

async function queryPayment(
  transactionReference,
) {
  if (!transactionReference) {
    throw new Error(
      'PayTabs transaction reference is required',
    );
  }

  const {
    profileId,
  } = getPayTabsConfig();

  return sendPayTabsRequest(
    '/payment/query',
    {
      profile_id: profileId,
      tran_ref:
        transactionReference,
    },
  );
}

function isPaymentApproved(
  paytabsResponse,
) {
  return (
    paytabsResponse?.payment_result
      ?.response_status === 'A'
  );
}


async function refundPayment({
  transactionReference,
  orderId,
  orderNumber,
  amount,
  currency = 'ILS',
  reason,
}) {
  const {
    profileId,
  } = getPayTabsConfig();

  const normalizedAmount =
    Number(amount);

  const originalTransactionReference =
    transactionReference
      ?.toString()
      .trim();

  if (!originalTransactionReference) {
    throw new Error(
      'Original PayTabs transaction reference is required'
    );
  }

  if (!orderId) {
    throw new Error(
      'Order id is required for refund'
    );
  }

  if (
    !Number.isFinite(normalizedAmount) ||
    normalizedAmount <= 0
  ) {
    throw new Error(
      'Refund amount is invalid'
    );
  }

  const refundDescription = (
    reason ||
    `Refund for rejected Tourism app order #${orderNumber || orderId}`
  )
    .toString()
    .trim()
    .slice(0, 128);

  const result =
    await sendPayTabsRequest(
      '/payment/request',
      {
        profile_id:
          profileId,

        tran_type:
          'refund',

        tran_class:
          'ecom',

        cart_id:
          `refund-${orderId}`,

        cart_description:
          refundDescription,

        cart_currency:
          currency
            .toString()
            .trim()
            .toUpperCase(),

        cart_amount:
          Number(
            normalizedAmount.toFixed(2)
          ),

        tran_ref:
          originalTransactionReference,
      }
    );

  return {
    approved:
      isPaymentApproved(result),

    transactionReference:
      result.tran_ref || null,

    previousTransactionReference:
      result.previous_tran_ref ||
      originalTransactionReference,

    responseStatus:
      result.payment_result
        ?.response_status || null,

    responseCode:
      result.payment_result
        ?.response_code || null,

    responseMessage:
      result.payment_result
        ?.response_message || null,

    raw:
      result,
  };
}

module.exports = {
  createHostedPayment,
  queryPayment,
  isPaymentApproved,
  refundPayment,
};