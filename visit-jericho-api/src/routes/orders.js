const express = require('express');

const {
  requireAuth,
} = require('../middleware/adminAuth');

const {
  sendVendorOrderPushToProfile,
} = require('../services/pushNotificationService');

const {
  createCustomerOrder,
  listOrdersForCustomer,
  getOrderForCustomer,
  cancelOrderForCustomer,
} = require('../services/ordersService');

const router = express.Router();

const CUSTOMER_ROLES = new Set([
  'visitor',
  'student',
  'family',
]);

function requireCustomerRole(
  req,
  res,
  next
) {
  const role = String(
    req.profile?.role || ''
  )
    .trim()
    .toLowerCase();

  if (!CUSTOMER_ROLES.has(role)) {
    return res.status(403).json({
      error:
        'Only visitor, student, or family accounts can place orders',
    });
  }

  return next();
}

/*
 * POST /orders
 *
 * إنشاء طلب جديد للزبون.
 */
router.post(
  '/',
  requireAuth,
  requireCustomerRole,
  async (req, res) => {
    try {
      const result =
        await createCustomerOrder(
          req.supabaseAdmin,
          req.profile,
          req.body || {}
        );

      if (result.error) {
        return res.status(400).json({
          error: result.error,
        });
      }

      try {
  const order = result.order;

  if (order?.shopId) {
    const {
      data: shop,
      error: shopError,
    } = await req.supabaseAdmin
      .from('vendor_shops')
      .select(
        'id, owner_profile_id, name_en'
      )
      .eq('id', order.shopId)
      .maybeSingle();

    if (shopError) {
      throw shopError;
    }

    if (shop?.owner_profile_id) {
      const pushResult =
        await sendVendorOrderPushToProfile(
          req.supabaseAdmin,
          shop.owner_profile_id,
          {
            title: 'New Order 🛒',
            body:
              `You received a new order #${order.orderNumber}. Total: ${order.total} ${order.currency || 'ILS'}.`,
            data: {
              type: 'vendor_new_order',
              orderId: order.id,
              orderNumber:
                order.orderNumber,
              shopId: order.shopId,
              status: order.status,
            },
          }
        );

      console.log(
        'New vendor order push result:',
        pushResult
      );
    }
  }
} catch (pushError) {
  /*
   * Notification failure must not cancel
   * a successfully created order.
   */
  console.error(
    'New vendor order push error:',
    pushError
  );
}

      return res.status(201).json({
        order: result.order,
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
 * GET /orders/my
 *
 * عرض جميع طلبات المستخدم الحالي.
 */
router.get(
  '/my',
  requireAuth,
  requireCustomerRole,
  async (req, res) => {
    try {
      const orders =
        await listOrdersForCustomer(
          req.supabaseAdmin,
          req.profile.id
        );

      return res.status(200).json({
        orders,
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
 * GET /orders/:id
 *
 * عرض طلب واحد، بشرط أن يكون للمستخدم الحالي.
 */
router.get(
  '/:id',
  requireAuth,
  requireCustomerRole,
  async (req, res) => {
    try {
      const order =
        await getOrderForCustomer(
          req.supabaseAdmin,
          req.profile.id,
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
 * PATCH /orders/:id/cancel
 *
 * إلغاء الطلب، بشرط أن يكون بحالة pending.
 */
router.patch(
  '/:id/cancel',
  requireAuth,
  requireCustomerRole,
  async (req, res) => {
    try {
      const result =
        await cancelOrderForCustomer(
          req.supabaseAdmin,
          req.profile.id,
          req.params.id,
          req.body?.reason || ''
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

try {
  const order = result.order;

  if (order?.shopId) {
    const {
      data: shop,
      error: shopError,
    } = await req.supabaseAdmin
      .from('vendor_shops')
      .select(
        'id, owner_profile_id, name_en'
      )
      .eq('id', order.shopId)
      .maybeSingle();

    if (shopError) {
      throw shopError;
    }

    if (shop?.owner_profile_id) {
      const cancellationReason =
        String(
          req.body?.reason || ''
        ).trim();

      const pushResult =
        await sendVendorOrderPushToProfile(
          req.supabaseAdmin,
          shop.owner_profile_id,
          {
            title:
              'Order Cancelled ❌',

            body: cancellationReason
              ? `Order #${order.orderNumber} was cancelled by the customer. Reason: ${cancellationReason}`
              : `Order #${order.orderNumber} was cancelled by the customer.`,

            data: {
              type:
                'vendor_order_cancelled',

              orderId:
                order.id,

              orderNumber:
                order.orderNumber,

              shopId:
                order.shopId,

              status:
                'cancelled',
            },
          }
        );

      console.log(
        'Vendor cancelled order push result:',
        pushResult
      );
    }
  }
} catch (pushError) {
  console.error(
    'Vendor cancelled order push error:',
    pushError
  );
}

return res.status(200).json({
  order: result.order,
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

module.exports = router;