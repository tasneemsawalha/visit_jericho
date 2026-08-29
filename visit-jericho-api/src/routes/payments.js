const express = require('express');

const {
  requireCustomer,
} = require('../middleware/customerAuth');

const {
  supabaseAdmin,
} = require('../middleware/adminAuth');

const {
  sendVendorOrderPushToProfile,
} = require('../services/pushNotificationService');

const {
  createCustomerOrder,
  getOrderForCustomer,
} = require('../services/ordersService');

const {
  createHostedPayment,
  queryPayment,
  isPaymentApproved,
} = require('../services/paytabsService');

const router = express.Router();

function text(value) {
  return String(value ?? '').trim();
}

function moneyToMinorUnits(value) {
  const number = Number(value);

  if (!Number.isFinite(number)) {
    return null;
  }

  return Math.round(number * 100);
}

function getPublicApiBaseUrl() {
  const value = text(
    process.env.PUBLIC_API_URL
  ).replace(/\/+$/, '');

  if (!value) {
    throw new Error(
      'PUBLIC_API_URL is missing'
    );
  }

  if (!/^https:\/\//i.test(value)) {
    throw new Error(
      'PUBLIC_API_URL must use public HTTPS'
    );
  }

  return value;
}

async function loadRawOrder(
  db,
  orderId
) {
  const {
    data,
    error,
  } = await db
    .from('vendor_orders')
    .select('*')
    .eq('id', orderId)
    .maybeSingle();

  if (error) {
    throw error;
  }

  return data || null;
}

async function updatePaymentFields(
  db,
  orderId,
  patch
) {
  const {
    data,
    error,
  } = await db
    .from('vendor_orders')
    .update({
      ...patch,
      updated_at:
        new Date().toISOString(),
    })
    .eq('id', orderId)
    .select('*')
    .single();

  if (error) {
    throw error;
  }

  return data;
}


async function notifyVendorForPaidOnlineOrder(
  db,
  orderId
) {
  let claimedOrder = null;

  try {
    /*
     * Claim the notification atomically.
     * Only a paid order that has not been
     * processed before can pass this update.
     */
    const {
      data: order,
      error,
    } = await db
      .from('vendor_orders')
      .update({
        vendor_new_order_notified_at:
          new Date().toISOString(),
      })
      .eq('id', orderId)
      .eq('payment_status', 'paid')
      .is(
        'vendor_new_order_notified_at',
        null
      )
      .select(
        'id, order_number, shop_id, total, currency, status'
      )
      .maybeSingle();

    if (error) {
      throw error;
    }

    /*
     * Nothing returned means:
     * - not paid yet, or
     * - notification was already processed.
     */
    if (!order) {
      return {
        sent: 0,
        failed: 0,
        reason:
          'already_notified_or_not_paid',
      };
    }

    claimedOrder = order;

    const {
      data: shop,
      error: shopError,
    } = await db
      .from('vendor_shops')
      .select(
        'id, owner_profile_id, name_en'
      )
      .eq('id', order.shop_id)
      .maybeSingle();

    if (shopError) {
      throw shopError;
    }

    if (!shop?.owner_profile_id) {
      throw new Error(
        'Vendor owner profile was not found'
      );
    }

    const pushResult =
      await sendVendorOrderPushToProfile(
        db,
        shop.owner_profile_id,
        {
          title: 'New Order 🛒',
          body:
            `You received a new paid order #${order.order_number}. Total: ${Number(order.total || 0)} ${order.currency || 'ILS'}.`,
          data: {
            type:
              'vendor_new_order',
            orderId:
              order.id,
            orderNumber:
              order.order_number,
            shopId:
              order.shop_id,
            status:
              order.status,
            paymentStatus:
              'paid',
          },
        }
      );

    console.log(
      'Paid online vendor order push result:',
      pushResult
    );

    return pushResult;
  } catch (error) {
    /*
     * If the sending process itself failed,
     * release the claim so a later callback
     * or payment-status check can retry.
     */
    if (claimedOrder?.id) {
      const {
        error: resetError,
      } = await db
        .from('vendor_orders')
        .update({
          vendor_new_order_notified_at:
            null,
        })
        .eq(
          'id',
          claimedOrder.id
        );

      if (resetError) {
        console.error(
          'Could not reset vendor notification claim:',
          resetError
        );
      }
    }

    throw error;
  }
}

async function cancelUnpaidOrder(
  db,
  orderRow,
  reason
) {
  if (
    !orderRow ||
    orderRow.status !== 'pending'
  ) {
    return;
  }

  const {
    error,
  } = await db.rpc(
    'set_vendor_order_status',
    {
      p_order_id:
        orderRow.id,

      p_actor_profile_id:
        orderRow.customer_profile_id,

      p_actor_type:
        'customer',

      p_new_status:
        'cancelled',

      p_reason:
        reason || null,
    }
  );

  if (error) {
    throw error;
  }
}

function validatePayTabsResult(
  orderRow,
  paytabsResult
) {
  const cartId = text(
    paytabsResult?.cart_id ??
    paytabsResult?.cartId
  );

  if (
    !cartId ||
    cartId !== orderRow.id
  ) {
    return 'PayTabs cart id does not match the order';
  }

  const resultCurrency = text(
    paytabsResult?.cart_currency ??
    paytabsResult?.cartCurrency
  ).toUpperCase();

  const orderCurrency = text(
    orderRow.currency || 'ILS'
  ).toUpperCase();

  if (
    !resultCurrency ||
    resultCurrency !== orderCurrency
  ) {
    return 'PayTabs currency does not match the order';
  }

  const resultAmount =
    moneyToMinorUnits(
      paytabsResult?.cart_amount ??
      paytabsResult?.cartAmount
    );

  const orderAmount =
    moneyToMinorUnits(
      orderRow.total
    );

  if (
    resultAmount == null ||
    orderAmount == null ||
    resultAmount !== orderAmount
  ) {
    return 'PayTabs amount does not match the order';
  }

  return null;
}

async function applyPayTabsResult(
  db,
  orderRow,
  paytabsResult,
  {
    finalResponse = false,
  } = {}
) {
  const validationError =
    validatePayTabsResult(
      orderRow,
      paytabsResult
    );

  if (validationError) {
    const error =
      new Error(validationError);

    error.statusCode = 400;

    throw error;
  }

  const transactionReference = text(
    paytabsResult?.tran_ref ??
    paytabsResult?.tranRef
  );

  if (
    orderRow.payment_transaction_ref &&
    transactionReference &&
    orderRow.payment_transaction_ref !==
      transactionReference
  ) {
    const error = new Error(
      'PayTabs transaction reference does not match the order'
    );

    error.statusCode = 400;

    throw error;
  }

  const paymentResult =
    paytabsResult?.payment_result || {};

  const responseStatus = text(
    paymentResult.response_status
  ).toUpperCase();

  const responseCode = text(
    paymentResult.response_code
  );

  const responseMessage = text(
    paymentResult.response_message
  );

  const approved =
    isPaymentApproved(
      paytabsResult
    );

  const failed =
    !approved &&
    (
      finalResponse ||
      responseStatus === 'D' ||
      responseStatus === 'E'
    );

  const paymentStatus =
    approved
      ? 'paid'
      : failed
          ? 'failed'
          : 'pending';

  await updatePaymentFields(
    db,
    orderRow.id,
    {
      payment_provider:
        'paytabs',

      payment_status:
        paymentStatus,

      payment_transaction_ref:
        transactionReference ||
        orderRow.payment_transaction_ref ||
        null,

      payment_response_code:
        responseCode || null,

      payment_response_message:
        responseMessage ||
        responseStatus ||
        null,

      paid_at:
        approved
          ? new Date().toISOString()
          : null,
    }
  );


  if (approved) {
  try {
    await notifyVendorForPaidOnlineOrder(
      db,
      orderRow.id
    );
  } catch (pushError) {
    console.error(
      'Paid online vendor notification error:',
      pushError
    );
  }
}

  if (failed) {
    await cancelUnpaidOrder(
      db,
      orderRow,
      responseMessage ||
        'Online payment was not completed'
    );
  }

  return paymentStatus;
}

/*
 * Create the order and PayTabs payment page.
 *
 * POST /payments/paytabs/create
 */
router.post(
  '/paytabs/create',
  requireCustomer,
  async (req, res) => {
    const db =
      req.supabaseAdmin;

    let createdOrder = null;

    try {
      /*
       * Validate the callback URL before
       * creating and reserving the order.
       */
      const publicApiUrl =
        getPublicApiBaseUrl();

      const orderResult =
        await createCustomerOrder(
          db,
          req.profile,
          {
            ...(req.body || {}),

            payment_method:
              'online',

            paymentMethod:
              'online',
          },
          {
            allowOnline: true,
          }
        );

      if (orderResult.error) {
        return res.status(400).json({
          error:
            orderResult.error,
        });
      }

      createdOrder =
        orderResult.order;

      if (!createdOrder) {
        return res.status(500).json({
          error:
            'Order could not be created',
        });
      }

      await updatePaymentFields(
        db,
        createdOrder.id,
        {
          payment_provider:
            'paytabs',

          payment_status:
            'pending',

          payment_transaction_ref:
            null,

          payment_url:
            null,

          payment_response_code:
            null,

          payment_response_message:
            null,

          paid_at:
            null,
        }
      );

      const payment =
        await createHostedPayment({
          orderId:
            createdOrder.id,

          orderNumber:
            createdOrder.orderNumber,

          amount:
            createdOrder.total,

          currency:
            createdOrder.currency ||
            'ILS',

          description:
            `Tourism app order #${createdOrder.orderNumber}`,

          callbackUrl:
            `${publicApiUrl}/payments/paytabs/callback`,

          returnUrl:
            `${publicApiUrl}/payments/paytabs/return`,

          customer: {
            name:
              createdOrder.customerName,

            email:
              req.profile.email || '',

            phone:
              createdOrder.customerPhone,

            address:
              createdOrder.deliveryAddress ||
              '',
          },
        });

      const approvedImmediately =
        payment.responseStatus === 'A';

      if (
        !approvedImmediately &&
        !payment.redirectUrl
      ) {
        throw new Error(
          payment.responseMessage ||
          'PayTabs did not return a payment page URL'
        );
      }

      await updatePaymentFields(
        db,
        createdOrder.id,
        {
          payment_provider:
            'paytabs',

          payment_status:
            approvedImmediately
              ? 'paid'
              : 'pending',

          payment_transaction_ref:
            payment.transactionReference ||
            null,

          payment_url:
            payment.redirectUrl ||
            null,

          payment_response_code:
            payment.responseCode ||
            null,

          payment_response_message:
            payment.responseMessage ||
            null,

          paid_at:
            approvedImmediately
              ? new Date().toISOString()
              : null,
        }
      );


      if (approvedImmediately) {
  try {
    await notifyVendorForPaidOnlineOrder(
      db,
      createdOrder.id
    );
  } catch (pushError) {
    console.error(
      'Immediate paid online vendor notification error:',
      pushError
    );
  }
}

      const order =
        await getOrderForCustomer(
          db,
          req.profile.id,
          createdOrder.id
        );

      return res.status(201).json({
        order,

        redirectUrl:
          payment.redirectUrl,

        paymentStatus:
          approvedImmediately
            ? 'paid'
            : 'pending',
      });
    } catch (error) {
      console.error(
        'Create PayTabs payment error:',
        error
      );

      /*
       * The order reserved stock.
       * Restore it when payment-page
       * creation fails.
       */
      if (createdOrder?.id) {
        try {
          const rawOrder =
            await loadRawOrder(
              db,
              createdOrder.id
            );

          await updatePaymentFields(
            db,
            createdOrder.id,
            {
              payment_provider:
                'paytabs',

              payment_status:
                'failed',

              payment_response_message:
                error.message ||
                'Could not create PayTabs payment',
            }
          );

          await cancelUnpaidOrder(
            db,
            rawOrder,
            'Could not start online payment'
          );
        } catch (cleanupError) {
          console.error(
            'PayTabs cleanup error:',
            cleanupError
          );
        }
      }

      return res.status(
        error.statusCode || 500
      ).json({
        error:
          error.message ||
          'Could not start online payment',
      });
    }
  }
);

/*
 * PayTabs server-to-server callback.
 *
 * POST /payments/paytabs/callback
 */
router.post(
  '/paytabs/callback',
  express.urlencoded({
    extended: false,
  }),
  async (req, res) => {
    try {
      if (!supabaseAdmin) {
        return res.status(503).json({
          error:
            'Payment service unavailable',
        });
      }

      const transactionReference =
        text(
          req.body?.tran_ref ??
          req.body?.tranRef
        );

      if (!transactionReference) {
        return res.status(400).json({
          error:
            'Transaction reference is required',
        });
      }

      /*
       * Do not trust only the callback body.
       * Query PayTabs directly using the
       * Server Key.
       */
      const paytabsResult =
        await queryPayment(
          transactionReference
        );

      const orderId = text(
        paytabsResult?.cart_id ??
        paytabsResult?.cartId
      );

      if (!orderId) {
        return res.status(400).json({
          error:
            'PayTabs cart id is missing',
        });
      }

      const orderRow =
        await loadRawOrder(
          supabaseAdmin,
          orderId
        );

      if (!orderRow) {
        return res.status(404).json({
          error:
            'Order not found',
        });
      }

      if (
        orderRow.payment_method !==
        'online'
      ) {
        return res.status(400).json({
          error:
            'Order is not an online payment order',
        });
      }

      /*
       * PayTabs can send the callback again.
       * Keep this endpoint idempotent.
       */
      if (
        orderRow.payment_status ===
        'paid'
      ) {
        return res.status(200).json({
          ok: true,
          alreadyProcessed: true,
        });
      }

      const paymentStatus =
        await applyPayTabsResult(
          supabaseAdmin,
          orderRow,
          paytabsResult,
          {
            finalResponse: true,
          }
        );

      return res.status(200).json({
        ok: true,
        paymentStatus,
      });
    } catch (error) {
      console.error(
        'PayTabs callback error:',
        error
      );

      return res.status(
        error.statusCode || 500
      ).json({
        error:
          error.message ||
          'Could not process PayTabs callback',
      });
    }
  }
);

/*
 * The Flutter app calls this after the
 * customer returns from the browser.
 *
 * GET /payments/paytabs/orders/:orderId/status
 */
router.get(
  '/paytabs/orders/:orderId/status',
  requireCustomer,
  async (req, res) => {
    try {
      const order =
        await getOrderForCustomer(
          req.supabaseAdmin,
          req.profile.id,
          req.params.orderId
        );

      if (!order) {
        return res.status(404).json({
          error:
            'Order not found',
        });
      }

      if (
        order.paymentMethod !==
        'online'
      ) {
        return res.status(400).json({
          error:
            'Order does not use online payment',
        });
      }

      if (
        order.paymentStatus ===
          'paid' ||
        order.paymentStatus ===
          'failed' ||
        !order.paymentTransactionRef
      ) {
        return res.status(200).json({
          order,
          paymentStatus:
            order.paymentStatus,
        });
      }

      const paytabsResult =
        await queryPayment(
          order.paymentTransactionRef
        );

      const rawOrder =
        await loadRawOrder(
          req.supabaseAdmin,
          order.id
        );

      if (!rawOrder) {
        return res.status(404).json({
          error:
            'Order not found',
        });
      }

      await applyPayTabsResult(
        req.supabaseAdmin,
        rawOrder,
        paytabsResult,
        {
          /*
           * A query can still be pending,
           * so do not cancel it unless it
           * is explicitly declined/error.
           */
          finalResponse: false,
        }
      );

      const refreshedOrder =
        await getOrderForCustomer(
          req.supabaseAdmin,
          req.profile.id,
          order.id
        );

      return res.status(200).json({
        order:
          refreshedOrder,

        paymentStatus:
          refreshedOrder
            ?.paymentStatus ||
          'pending',
      });
    } catch (error) {
      console.error(
        'Query PayTabs payment error:',
        error
      );

      return res.status(
        error.statusCode || 500
      ).json({
        error:
          error.message ||
          'Could not query payment status',
      });
    }
  }
);

function sendReturnPage(res) {
  res.type('html').send(`
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">

  <meta
    name="viewport"
    content="width=device-width, initial-scale=1"
  >

  <title>Tourism App Payment</title>

  <style>
    body {
      margin: 0;
      min-height: 100vh;
      display: grid;
      place-items: center;
      font-family: Arial, sans-serif;
      background: #f7f4ee;
      color: #172033;
    }

    .card {
      width: min(
        520px,
        calc(100% - 32px)
      );

      padding: 32px;
      box-sizing: border-box;
      border-radius: 22px;
      background: white;

      box-shadow:
        0 18px 50px
        rgba(0, 0, 0, 0.10);

      text-align: center;
    }

    h1 {
      margin: 0 0 12px;
    }

    p {
      line-height: 1.6;
      color: #647089;
    }
  </style>
</head>

<body>
  <main class="card">
    <h1>Payment processed</h1>

    <p>
      You can return to the tourism app.
      The app will verify the final payment status.
    </p>
  </main>
</body>
</html>
  `);
}

/*
 * Browser return page.
 * This page does not mark an order as paid.
 */
router.post(
  '/paytabs/return',
  express.urlencoded({
    extended: false,
  }),
  (req, res) => {
    sendReturnPage(res);
  }
);

router.get(
  '/paytabs/return',
  (req, res) => {
    sendReturnPage(res);
  }
);

module.exports = router;