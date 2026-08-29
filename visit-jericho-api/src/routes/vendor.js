const express = require('express');
const { requireVendor } = require('../middleware/vendorAuth');
const {
  upload,
  uploadVendorImageToSupabase,
} = require('../services/vendorPhotosService');
const {
  getShopByOwnerId,
  updateShopByOwner,
  listProductsForShop,
  createProduct,
  updateProduct,
  deleteProduct,
  mapShopRow,
} = require('../services/vendorShopsService');

const {
  sendOrderPushToProfile,
} = require('../services/pushNotificationService');

const {
  refundPayment,
} = require('../services/paytabsService');
const {
  listOrdersForVendor,
  getOrderForVendor,
  confirmCashPaymentForVendor,
  confirmCashRefundForVendor,
  updateOrderStatusForVendor,
  countOpenOrdersForVendor,
} = require('../services/ordersService');


const {
  getVendorFinanceSummary,
} = require(
  '../services/vendorFinanceService'
);


const router = express.Router();

function text(value) {
  return String(value ?? '').trim();
}

async function updateRefundFields(
  db,
  shopId,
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
    .eq('shop_id', shopId)
    .select('*')
    .single();

  if (error) {
    throw error;
  }

  return data;
}

async function claimRefund(
  db,
  shopId,
  orderId
) {
  const {
    data,
    error,
  } = await db
    .from('vendor_orders')
    .update({
      refund_status:
        'pending',

      refund_transaction_ref:
        null,

      refund_response_code:
        null,

      refund_response_message:
        null,

      refunded_at:
        null,

      updated_at:
        new Date().toISOString(),
    })
    .eq('id', orderId)
    .eq('shop_id', shopId)
    .eq('status', 'pending')
    .in(
      'refund_status',
      [
        'none',
        'failed',
      ]
    )
    .select('id')
    .maybeSingle();

  if (error) {
    throw error;
  }

  return data != null;
}

async function loadOwnerShop(req, res, next) {
  try {
    const row = await getShopByOwnerId(req.supabaseAdmin, req.profile.id);
    if (!row) {
      req.vendorShop = null;
      return next();
    }
    req.vendorShop = mapShopRow(row, { includePending: true });
    req.vendorShopRow = row;
    return next();
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
}

function requireShop(req, res, next) {
  if (!req.vendorShopRow) {
    return res.status(404).json({ error: 'Shop not found. Complete your shop profile first.' });
  }
  return next();
}

router.get('/shop', requireVendor, loadOwnerShop, async (req, res) => {
  return res.status(200).json({ shop: req.vendorShop });
});



/*
 * GET /vendor/finance/summary
 *
 * ملخص أموال محل الفندور:
 * - إجمالي المبالغ المدفوعة
 * - إجمالي المبالغ المسترجعة
 * - الرصيد الصافي
 */
router.get(
  '/finance/summary',
  requireVendor,
  loadOwnerShop,
  requireShop,
  async (req, res) => {
    try {
      const result =
        await getVendorFinanceSummary(
          req.supabaseAdmin,
          req.vendorShopRow.id
        );

      if (result.error) {
        return res.status(400).json({
          error: result.error,
        });
      }

      return res.status(200).json(
        result
      );
    } catch (err) {
      console.error(
        'Vendor finance summary error:',
        err
      );

      return res.status(500).json({
        error:
          err?.message ||
          String(err),
      });
    }
  }
);

router.put('/shop', requireVendor, loadOwnerShop, async (req, res) => {
  try {
    const result = await updateShopByOwner(
      req.supabaseAdmin,
      req.profile.id,
      req.body || {}
    );
    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(200).json({ shop: result.shop });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.get('/products', requireVendor, loadOwnerShop, requireShop, async (req, res) => {
  try {
    const products = await listProductsForShop(req.supabaseAdmin, req.vendorShopRow.id);
    return res.status(200).json({ products });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.post('/products', requireVendor, loadOwnerShop, requireShop, async (req, res) => {
  try {
    const result = await createProduct(
      req.supabaseAdmin,
      req.vendorShopRow.id,
      req.body || {}
    );
    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(201).json({ product: result.product });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.put('/products/:id', requireVendor, loadOwnerShop, requireShop, async (req, res) => {
  try {
    const result = await updateProduct(
      req.supabaseAdmin,
      req.vendorShopRow.id,
      req.params.id,
      req.body || {}
    );
    if (result.error) return res.status(400).json({ error: result.error });
    return res.status(200).json({ product: result.product });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});

router.delete('/products/:id', requireVendor, loadOwnerShop, requireShop, async (req, res) => {
  try {
    const result = await deleteProduct(
      req.supabaseAdmin,
      req.vendorShopRow.id,
      req.params.id
    );
    if (result.error) return res.status(404).json({ error: result.error });
    return res.status(200).json({ ok: true });
  } catch (err) {
    return res.status(500).json({ error: String(err) });
  }
});



/*
 * GET /vendor/orders/open-count
 *
 * عدد الطلبات التي ما زالت مفتوحة للفندور.
 */
router.get(
  '/orders/open-count',
  requireVendor,
  loadOwnerShop,
  requireShop,
  async (req, res) => {
    try {
      const count =
        await countOpenOrdersForVendor(
          req.supabaseAdmin,
          req.vendorShopRow.id
        );

      return res.status(200).json({
        count,
      });
    } catch (err) {
      return res.status(500).json({
        error:
          err?.message ||
          String(err),
      });
    }
  }
);



/*
 * GET /vendor/orders
 *
 * عرض طلبات محل الفندور.
 * يمكن الفلترة مثل:
 * /vendor/orders?status=pending
 */
router.get(
  '/orders',
  requireVendor,
  loadOwnerShop,
  requireShop,
  async (req, res) => {
    try {
      const result =
        await listOrdersForVendor(
          req.supabaseAdmin,
          req.vendorShopRow.id,
          {
            status: req.query.status,
          }
        );

      if (result.error) {
        return res.status(400).json({
          error: result.error,
        });
      }

      return res.status(200).json({
        orders: result.orders,
      });
    } catch (err) {
      return res.status(500).json({
        error:
          err?.message ||
          String(err),
      });
    }
  }
);



/*
 * GET /vendor/orders/:id
 *
 * عرض تفاصيل طلب تابع لمحل الفندور.
 */
router.get(
  '/orders/:id',
  requireVendor,
  loadOwnerShop,
  requireShop,
  async (req, res) => {
    try {
      const order =
        await getOrderForVendor(
          req.supabaseAdmin,
          req.vendorShopRow.id,
          req.params.id
        );

      if (!order) {
        return res.status(404).json({
          error: 'Order not found',
        });
      }

      return res.status(200).json({
        order,
      });
    } catch (err) {
      return res.status(500).json({
        error:
          err?.message ||
          String(err),
      });
    }
  }
);

/*
 * PATCH /vendor/orders/:id/confirm-cash
 *
 * تأكيد أن الفندور استلم الدفع النقدي.
 *
 * يعمل فقط مع:
 * cash_on_pickup
 * cash_on_delivery
 */
router.patch(
  '/orders/:id/confirm-cash',
  requireVendor,
  loadOwnerShop,
  requireShop,
  async (req, res) => {
    try {
      const result =
        await confirmCashPaymentForVendor(
          req.supabaseAdmin,
          req.vendorShopRow.id,
          req.params.id
        );

      if (result.error) {
        return res.status(400).json({
          error: result.error,
        });
      }

      if (!result.order) {
        return res.status(404).json({
          error: 'Order not found',
        });
      }

      return res.status(200).json({
        order: result.order,

        alreadyPaid:
          result.alreadyPaid === true,
      });
    } catch (err) {
      console.error(
        'Confirm cash payment error:',
        err
      );

      return res.status(500).json({
        error:
          err?.message ||
          String(err),
      });
    }
  }
);



/*
 * PATCH /vendor/orders/:id/confirm-cash-refund
 *
 * تأكيد أن الفندور أعاد المبلغ النقدي للزبون.
 */
router.patch(
  '/orders/:id/confirm-cash-refund',
  requireVendor,
  loadOwnerShop,
  requireShop,
  async (req, res) => {
    try {
      const result =
        await confirmCashRefundForVendor(
          req.supabaseAdmin,
          req.vendorShopRow.id,
          req.params.id
        );

      if (result.error) {
        return res.status(400).json({
          error: result.error,
        });
      }

      if (!result.order) {
        return res.status(404).json({
          error: 'Order not found',
        });
      }

      return res.status(200).json({
        order: result.order,

        alreadyRefunded:
          result.alreadyRefunded ===
          true,
      });
    } catch (err) {
      console.error(
        'Confirm cash refund error:',
        err
      );

      return res.status(500).json({
        error:
          err?.message ||
          String(err),
      });
    }
  }
);
/*
 * PATCH /vendor/orders/:id/status
 *
 * تغيير حالة الطلب:
 * pending -> accepted/rejected
 * accepted -> preparing
 * preparing -> ready
 * ready -> completed أو out_for_delivery
 * out_for_delivery -> completed
 */
router.patch(
  '/orders/:id/status',
  requireVendor,
  loadOwnerShop,
  requireShop,
  async (req, res) => {
    const db =
      req.supabaseAdmin;

    const shopId =
      req.vendorShopRow.id;

    const orderId =
      req.params.id;

    try {
      const requestedStatus =
        text(
          req.body?.status
        ).toLowerCase();

      /*
       * الطلب المدفوع إلكترونيًا:
       * Refund أولًا، ثم Reject.
       */
      if (
        requestedStatus ===
        'rejected'
      ) {
        const reason = text(
          req.body?.reason ??
          req.body
            ?.rejection_reason ??
          req.body
            ?.rejectionReason
        );

        if (!reason) {
          return res
            .status(400)
            .json({
              error:
                'Rejection reason is required',
            });
        }

        let order =
          await getOrderForVendor(
            db,
            shopId,
            orderId,
            {
              includeUnpaidOnline:
                true,
            }
          );

        if (!order) {
          return res
            .status(404)
            .json({
              error:
                'Order not found',
            });
        }

        /*
         * لا نعمل Refund إذا كان الطلب
         * انتقل من pending إلى حالة أخرى.
         */
        if (
          order.status !==
          'pending'
        ) {
          return res
            .status(400)
            .json({
              error:
                'Only pending orders can be rejected',
            });
        }

        const needsRefund =
          order.paymentMethod ===
            'online' &&
          order.paymentStatus ===
            'paid';

        if (needsRefund) {
          if (
            order.refundStatus ===
            'pending'
          ) {
            return res
              .status(409)
              .json({
                error:
                  'Refund is already being processed',
              });
          }

          if (
            order.refundStatus !==
            'refunded'
          ) {
            if (
              !order
                .paymentTransactionRef
            ) {
              return res
                .status(400)
                .json({
                  error:
                    'Original PayTabs transaction reference is missing',
                });
            }

            /*
             * نحجز عملية Refund حتى لا
             * يعمل ضغط الزر مرتين Refund مزدوج.
             */
            const claimed =
              await claimRefund(
                db,
                shopId,
                orderId
              );

            if (!claimed) {
              order =
                await getOrderForVendor(
                  db,
                  shopId,
                  orderId,
                  {
                    includeUnpaidOnline:
                      true,
                  }
                );

              if (
                order?.refundStatus !==
                'refunded'
              ) {
                return res
                  .status(409)
                  .json({
                    error:
                      'Refund is already being processed',
                  });
              }
            } else {
              let refund;

              try {
                refund =
                  await refundPayment({
                    transactionReference:
                      order
                        .paymentTransactionRef,

                    orderId:
                      order.id,

                    orderNumber:
                      order.orderNumber,

                    amount:
                      order.total,

                    currency:
                      order.currency ||
                      'ILS',

                    reason:
                      `Rejected order #${order.orderNumber}: ${reason}`,
                  });
              } catch (refundError) {
                console.error(
                  'PayTabs refund error:',
                  refundError
                );

                await updateRefundFields(
                  db,
                  shopId,
                  orderId,
                  {
                    refund_status:
                      'failed',

                    refund_response_message:
                      refundError
                        ?.message ||
                      'Refund request failed',
                  }
                );

                return res
                  .status(
                    refundError
                      ?.statusCode ||
                    500
                  )
                  .json({
                    error:
                      refundError
                        ?.message ||
                      'Could not refund the payment',
                  });
              }

              const refundStatus =
                text(
                  refund
                    .responseStatus
                ).toUpperCase();

              /*
               * بعض عمليات Refund قد ترجع P
               * وتحتاج معالجة لاحقة.
               */
              if (
                refundStatus === 'P'
              ) {
                await updateRefundFields(
                  db,
                  shopId,
                  orderId,
                  {
                    refund_status:
                      'pending',

                    refund_transaction_ref:
                      refund
                        .transactionReference ||
                      null,

                    refund_response_code:
                      refund
                        .responseCode ||
                      null,

                    refund_response_message:
                      refund
                        .responseMessage ||
                      'Refund pending',
                  }
                );

                return res
                  .status(409)
                  .json({
                    error:
                      'Refund is pending. The order has not been rejected yet.',
                  });
              }

              if (!refund.approved) {
                await updateRefundFields(
                  db,
                  shopId,
                  orderId,
                  {
                    refund_status:
                      'failed',

                    refund_transaction_ref:
                      refund
                        .transactionReference ||
                      null,

                    refund_response_code:
                      refund
                        .responseCode ||
                      null,

                    refund_response_message:
                      refund
                        .responseMessage ||
                      refundStatus ||
                      'Refund was not approved',
                  }
                );

                return res
                  .status(400)
                  .json({
                    error:
                      refund
                        .responseMessage ||
                      'Refund was not approved',
                  });
              }

              /*
               * Refund نجح.
               */
              await updateRefundFields(
                db,
                shopId,
                orderId,
                {
                  refund_status:
                    'refunded',

                  refund_transaction_ref:
                    refund
                      .transactionReference ||
                    null,

                  refund_response_code:
                    refund
                      .responseCode ||
                    null,

                  refund_response_message:
                    refund
                      .responseMessage ||
                    'Authorised',

                  refunded_at:
                    new Date()
                      .toISOString(),
                }
              );
            }
          }
        }
      }

      /*
       * للطلب النقدي ينفذ مباشرة.
       * للطلب الإلكتروني يصل هنا فقط
       * بعد نجاح Refund.
       */
      const result =
        await updateOrderStatusForVendor(
          db,
          req.profile.id,
          shopId,
          orderId,
          req.body || {}
        );

      if (result.error) {
        return res
          .status(400)
          .json({
            error:
              result.error,
          });
      }

     if (!result.order) {
  return res
    .status(404)
    .json({
      error:
        'Order not found',
    });
}

/*
 * Send push notification to the customer
 * only after the order status was updated successfully.
 */
try {
  const order = result.order;

  const messages = {
    accepted: {
      title: 'Order Accepted ✅',
      body:
        `Your order #${order.orderNumber} has been accepted.`,
    },

    preparing: {
      title: 'Order Is Being Prepared 👨‍🍳',
      body:
        `Your order #${order.orderNumber} is now being prepared.`,
    },

    ready: {
      title: 'Order Ready 🛍️',
      body:
        `Your order #${order.orderNumber} is ready.`,
    },

    out_for_delivery: {
      title: 'Order On The Way 🚚',
      body:
        `Your order #${order.orderNumber} is out for delivery.`,
    },

    completed: {
      title: 'Order Completed ✅',
      body:
        `Your order #${order.orderNumber} has been completed.`,
    },

    rejected: {
      title: 'Order Rejected ❌',
      body:
        order.rejectionReason
          ? `Your order #${order.orderNumber} was rejected. Reason: ${order.rejectionReason}`
          : `Your order #${order.orderNumber} was rejected.`,
    },
  };

  const notification =
    messages[order.status];

  if (
    notification &&
    order.customerProfileId
  ) {
    const pushResult =
  await sendOrderPushToProfile(
    db,
    order.customerProfileId,
    {
          title:
            notification.title,

          body:
            notification.body,

          data: {
            type:
              'vendor_order_status',

            orderId:
              order.id,

            orderNumber:
              order.orderNumber,

            status:
              order.status,
          },
        }
      );

    console.log(
      'Vendor order push result:',
      pushResult
    );
  }
} catch (pushError) {
  /*
   * Notification failure must NOT undo
   * a successful order status update.
   */
  console.error(
    'Vendor order push error:',
    pushError
  );
}

return res
  .status(200)
  .json({
    order:
      result.order,
  });
    } catch (err) {
      console.error(
        'Vendor order status error:',
        err
      );

      return res
        .status(500)
        .json({
          error:
            err?.message ||
            String(err),
        });
    }
  }
);


router.post('/upload-image', requireVendor, loadOwnerShop, (req, res) => {
  upload.single('image')(req, res, async (err) => {
    if (err) return res.status(400).json({ error: err.message });

    if (!req.file) {
      return res.status(400).json({ error: 'No image file provided' });
    }

    try {
      const uploaded = await uploadVendorImageToSupabase(
        req.file,
        req.vendorShopRow?.id || req.profile?.id,
      );

      return res.status(201).json({
        url: uploaded.url,
        storagePath: uploaded.storagePath,
      });
    } catch (uploadError) {
      return res.status(400).json({
        error: uploadError.message || String(uploadError),
      });
    }
  });
});

module.exports = router;
