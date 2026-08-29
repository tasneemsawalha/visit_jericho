const ORDER_STATUSES = new Set([
  'pending',
  'accepted',
  'preparing',
  'ready',
  'out_for_delivery',
  'completed',
  'rejected',
  'cancelled',
]);

const FULFILLMENT_TYPES = new Set([
  'pickup',
  'delivery',
]);

const PAYMENT_METHODS = new Set([
  'cash_on_pickup',
  'cash_on_delivery',
  'online',
]);

function text(value) {
  return String(value ?? '').trim();
}

function normalizeStatus(value) {
  const status = text(value).toLowerCase();

  return ORDER_STATUSES.has(status)
    ? status
    : null;
}

function normalizeFulfillmentType(value) {
  const type = text(value).toLowerCase();

  return FULFILLMENT_TYPES.has(type)
    ? type
    : null;
}

function normalizePaymentMethod(value) {
  const method = text(value).toLowerCase();

  return PAYMENT_METHODS.has(method)
    ? method
    : null;
}

function normalizeOrderItems(items) {
  if (
    !Array.isArray(items) ||
    items.length === 0
  ) {
    return {
      error:
        'At least one product is required',
    };
  }

  if (items.length > 50) {
    return {
      error:
        'Too many products in one order',
    };
  }

  const quantitiesByProduct =
    new Map();

  for (const item of items) {
    const productId = text(
      item?.product_id ??
      item?.productId
    );

    const quantity = Number(
      item?.quantity
    );

    if (!productId) {
      return {
        error:
          'Product id is required',
      };
    }

    if (
      !Number.isInteger(quantity) ||
      quantity <= 0
    ) {
      return {
        error:
          'Product quantity must be a positive integer',
      };
    }

    quantitiesByProduct.set(
      productId,
      (
        quantitiesByProduct.get(
          productId
        ) || 0
      ) + quantity
    );
  }

  return {
    items: [
      ...quantitiesByProduct.entries(),
    ].map(
      ([productId, quantity]) => ({
        product_id: productId,
        quantity,
      })
    ),
  };
}

function mapOrderItemRow(row) {
  if (!row) {
    return null;
  }

  return {
    id: row.id,
    orderId: row.order_id,
    productId:
      row.product_id || '',

    productNameEn:
      row.product_name_en || '',

    productNameAr:
      row.product_name_ar || '',

    productImageUrl:
      row.product_image_url || '',

    unitPrice:
      Number(row.unit_price || 0),

    quantity:
      Number(row.quantity || 0),

    lineTotal:
      Number(row.line_total || 0),

    createdAt: row.created_at,
  };
}

function mapOrderRow(
  row,
  {
    items = [],
    shop = null,
  } = {}
) {
  if (!row) {
    return null;
  }

  return {
    id: row.id,

    orderNumber:
      Number(row.order_number),

    customerProfileId:
      row.customer_profile_id,

    shopId: row.shop_id,

    status: row.status,

    fulfillmentType:
      row.fulfillment_type,

   paymentMethod: row.payment_method,
paymentStatus: row.payment_status,

paymentProvider:
  row.payment_provider || '',

paymentTransactionRef:
  row.payment_transaction_ref || '',

paymentUrl:
  row.payment_url || '',

paymentResponseCode:
  row.payment_response_code || '',

paymentResponseMessage:
  row.payment_response_message || '',

paidAt:
  row.paid_at || null,


  refundStatus:
  row.refund_status || 'none',

refundTransactionRef:
  row.refund_transaction_ref || '',

refundResponseCode:
  row.refund_response_code || '',

refundResponseMessage:
  row.refund_response_message || '',

refundedAt:
  row.refunded_at || null,

currency: row.currency || 'ILS',
    customerName:
      row.customer_name || '',

    customerPhone:
      row.customer_phone || '',

    deliveryAddress:
      row.delivery_address || '',

    customerNotes:
      row.customer_notes || '',

    rejectionReason:
      row.rejection_reason || '',

    cancellationReason:
      row.cancellation_reason || '',

    subtotal:
      Number(row.subtotal || 0),

    deliveryFee:
      Number(row.delivery_fee || 0),

    total:
      Number(row.total || 0),

    acceptedAt:
      row.accepted_at,

    completedAt:
      row.completed_at,

    createdAt:
      row.created_at,

    updatedAt:
      row.updated_at,

    items,

    shop: shop
      ? {
          id: shop.id,

          nameEn:
            shop.name_en || '',

          nameAr:
            shop.name_ar || '',

          coverImageUrl:
            shop.cover_image_url || '',

          phone:
            shop.phone || '',
        }
      : null,
  };
}

async function loadOrderRelations(
  supabaseAdmin,
  orderRows
) {
  const rows = orderRows || [];

  if (rows.length === 0) {
    return [];
  }

  const orderIds = rows.map(
    (row) => row.id
  );

  const shopIds = [
    ...new Set(
      rows
        .map(
          (row) => row.shop_id
        )
        .filter(Boolean)
    ),
  ];

  const {
    data: itemRows,
    error: itemsError,
  } = await supabaseAdmin
    .from('vendor_order_items')
    .select('*')
    .in('order_id', orderIds)
    .order(
      'created_at',
      {
        ascending: true,
      }
    );

  if (itemsError) {
    throw itemsError;
  }

  let shopRows = [];

  if (shopIds.length > 0) {
    const {
      data,
      error: shopsError,
    } = await supabaseAdmin
      .from('vendor_shops')
      .select(
        [
          'id',
          'name_en',
          'name_ar',
          'cover_image_url',
          'phone',
        ].join(',')
      )
      .in('id', shopIds);

    if (shopsError) {
      throw shopsError;
    }

    shopRows = data || [];
  }

  const itemsByOrderId =
    new Map();

  for (
    const itemRow
    of itemRows || []
  ) {
    const list =
      itemsByOrderId.get(
        itemRow.order_id
      ) || [];

    list.push(
      mapOrderItemRow(itemRow)
    );

    itemsByOrderId.set(
      itemRow.order_id,
      list
    );
  }

  const shopsById = new Map(
    shopRows.map(
      (shop) => [
        shop.id,
        shop,
      ]
    )
  );

  return rows.map(
    (row) =>
      mapOrderRow(
        row,
        {
          items:
            itemsByOrderId.get(
              row.id
            ) || [],

          shop:
            shopsById.get(
              row.shop_id
            ) || null,
        }
      )
  );
}

async function getOrderById(
  supabaseAdmin,
  orderId
) {
  const {
    data,
    error,
  } = await supabaseAdmin
    .from('vendor_orders')
    .select('*')
    .eq('id', orderId)
    .maybeSingle();

  if (error) {
    throw error;
  }

  if (!data) {
    return null;
  }

  const orders =
    await loadOrderRelations(
      supabaseAdmin,
      [data]
    );

  return orders[0] || null;
}

async function createCustomerOrder(
  supabaseAdmin,
  profile,
  body = {},
  {
    allowOnline = false,
  } = {}
) {
  const shopId = text(
    body.shop_id ??
    body.shopId
  );

  if (!shopId) {
    return {
      error:
        'Shop id is required',
    };
  }

  const normalizedItems =
    normalizeOrderItems(
      body.items
    );

  if (normalizedItems.error) {
    return normalizedItems;
  }

  const fulfillmentType =
    normalizeFulfillmentType(
      body.fulfillment_type ??
      body.fulfillmentType
    );

  if (!fulfillmentType) {
    return {
      error:
        'Fulfillment type must be pickup or delivery',
    };
  }

  const paymentMethod =
    normalizePaymentMethod(
      body.payment_method ??
      body.paymentMethod
    );

  if (!paymentMethod) {
    return {
      error:
        'Valid payment method is required',
    };
  }


  if (
  paymentMethod === 'online' &&
  !allowOnline
) {
  return {
    error:
      'Online payment must be started through the payment endpoint',
  };
}

  // Online payment will be added later.
  

  if (
  fulfillmentType === 'pickup' &&
  paymentMethod !== 'cash_on_pickup' &&
  paymentMethod !== 'online'
) {
  return {
    error:
      'Pickup orders must use cash on pickup or online payment',
  };
}

  if (
  fulfillmentType === 'delivery' &&
  paymentMethod !== 'cash_on_delivery' &&
  paymentMethod !== 'online'
) {
  return {
    error:
      'Delivery orders must use cash on delivery or online payment',
  };
}

  const customerName = text(
    body.customer_name ??
    body.customerName ??
    profile?.full_name
  );

  const customerPhone = text(
    body.customer_phone ??
    body.customerPhone ??
    profile?.phone
  );

  const deliveryAddress = text(
    body.delivery_address ??
    body.deliveryAddress
  );

  const customerNotes = text(
    body.customer_notes ??
    body.customerNotes
  );

  if (!customerName) {
    return {
      error:
        'Customer name is required',
    };
  }

  if (!customerPhone) {
    return {
      error:
        'Customer phone is required',
    };
  }

  if (
    fulfillmentType === 'delivery' &&
    !deliveryAddress
  ) {
    return {
      error:
        'Delivery address is required',
    };
  }

  const {
    data,
    error,
  } = await supabaseAdmin.rpc(
    'create_vendor_order',
    {
      p_customer_profile_id:
        profile.id,

      p_shop_id:
        shopId,

      p_items:
        normalizedItems.items,

      p_fulfillment_type:
        fulfillmentType,

      p_payment_method:
        paymentMethod,

      p_customer_name:
        customerName,

      p_customer_phone:
        customerPhone,

      p_delivery_address:
        deliveryAddress || null,

      p_customer_notes:
        customerNotes || null,
    }
  );

  if (error) {
    return {
      error: error.message,
    };
  }

  const orderId =
    data?.order_id ??
    data?.orderId ??
    data?.id;

  if (!orderId) {
    return {
      error:
        'Order could not be created',
    };
  }

  const order =
    await getOrderById(
      supabaseAdmin,
      orderId
    );

  return {
    order,
  };
}

async function listOrdersForCustomer(
  supabaseAdmin,
  profileId
) {
  const {
    data,
    error,
  } = await supabaseAdmin
    .from('vendor_orders')
    .select('*')
    .eq(
      'customer_profile_id',
      profileId
    )
    .order(
      'created_at',
      {
        ascending: false,
      }
    );

  if (error) {
    throw error;
  }

  return loadOrderRelations(
    supabaseAdmin,
    data || []
  );
}

async function getOrderForCustomer(
  supabaseAdmin,
  profileId,
  orderId
) {
  const {
    data,
    error,
  } = await supabaseAdmin
    .from('vendor_orders')
    .select('*')
    .eq('id', orderId)
    .eq(
      'customer_profile_id',
      profileId
    )
    .maybeSingle();

  if (error) {
    throw error;
  }

  if (!data) {
    return null;
  }

  const orders =
    await loadOrderRelations(
      supabaseAdmin,
      [data]
    );

  return orders[0] || null;
}

async function cancelOrderForCustomer(
  supabaseAdmin,
  profileId,
  orderId,
  reason = ''
) {


      const existing =
    await getOrderForCustomer(
      supabaseAdmin,
      profileId,
      orderId
    );

  if (!existing) {
    return {
      error: 'Order not found',
    };
  }

  if (
    existing.paymentMethod === 'online' &&
    existing.paymentStatus === 'paid'
  ) {
    return {
      error:
        'Paid online orders cannot be cancelled automatically. Please contact the shop for a refund.',
    };
  }
  const {
    data,
    error,
  } = await supabaseAdmin.rpc(
    'set_vendor_order_status',
    {
      p_order_id:
        orderId,

      p_actor_profile_id:
        profileId,

      p_actor_type:
        'customer',

      p_new_status:
        'cancelled',

      p_reason:
        text(reason) || null,
    }
  );

  if (error) {
    return {
      error: error.message,
    };
  }

  const updatedOrderId =
    data?.order_id ??
    data?.orderId ??
    data?.id ??
    orderId;

  return {
    order:
      await getOrderForCustomer(
        supabaseAdmin,
        profileId,
        updatedOrderId
      ),
  };
}

async function listOrdersForVendor(
  supabaseAdmin,
  shopId,
  {
    status,
  } = {}
) {
  let query = supabaseAdmin
    .from('vendor_orders')
    .select('*')
    .eq('shop_id', shopId)
    .order(
      'created_at',
      {
        ascending: false,
      }
    );

  const safeStatus =
    normalizeStatus(status);

  if (
    status &&
    !safeStatus
  ) {
    return {
      error:
        'Invalid order status',
    };
  }

  if (safeStatus) {
    query = query.eq(
      'status',
      safeStatus
    );
  }

  const { data, error } = await query;

if (error) throw error;

const visibleRows = (data || []).filter(
  (row) =>
    row.payment_method !== 'online' ||
    row.payment_status === 'paid'
);

return {
  orders: await loadOrderRelations(
    supabaseAdmin,
    visibleRows
  ),
};
}

async function getOrderForVendor(
  supabaseAdmin,
  shopId,
  orderId,
  {
    includeUnpaidOnline = false,
  } = {}
) {
  const {
    data,
    error,
  } = await supabaseAdmin
    .from('vendor_orders')
    .select('*')
    .eq('id', orderId)
    .eq('shop_id', shopId)
    .maybeSingle();

  if (error) {
    throw error;
  }

  if (!data) {
    return null;
  }

  if (
  !includeUnpaidOnline &&
  data.payment_method === 'online' &&
  data.payment_status !== 'paid'
) {
  return null;
}

  const orders =
    await loadOrderRelations(
      supabaseAdmin,
      [data]
    );

  return orders[0] || null;
}

async function confirmCashPaymentForVendor(
  supabaseAdmin,
  shopId,
  orderId
) {
  const existing =
    await getOrderForVendor(
      supabaseAdmin,
      shopId,
      orderId,
      {
        includeUnpaidOnline: true,
      }
    );

  if (!existing) {
    return {
      error: 'Order not found',
    };
  }

  const cashMethods = new Set([
    'cash_on_pickup',
    'cash_on_delivery',
  ]);

  if (
    !cashMethods.has(
      existing.paymentMethod
    )
  ) {
    return {
      error:
        'Only cash orders can be confirmed using this action',
    };
  }

  if (
    existing.status === 'rejected' ||
    existing.status === 'cancelled'
  ) {
    return {
      error:
        'Rejected or cancelled orders cannot be marked as paid',
    };
  }

  /*
   * إذا تم تأكيد الدفع مسبقًا،
   * نرجع الطلب بدون إعادة تنفيذ العملية.
   */
  if (
    existing.paymentStatus === 'paid'
  ) {
    return {
      order: existing,
      alreadyPaid: true,
    };
  }

  const allowedStatuses =
  existing.paymentMethod ===
  'cash_on_pickup'
    ? new Set([
        'ready',
        'completed',
      ])
    : new Set([
        'out_for_delivery',
        'completed',
      ]);

if (
  !allowedStatuses.has(
    existing.status
  )
) {
  return {
    error:
      existing.paymentMethod ===
      'cash_on_pickup'
        ? 'Cash on pickup can be confirmed only when the order is ready or completed'
        : 'Cash on delivery can be confirmed only when the order is out for delivery or completed',
  };
}

  const now =
    new Date().toISOString();

  const {
    data,
    error,
  } = await supabaseAdmin
    .from('vendor_orders')
    .update({
      payment_status: 'paid',
      payment_provider: 'cash',

      payment_response_code: null,

      payment_response_message:
        'Cash received by vendor',

      paid_at: now,
      updated_at: now,
    })
    .eq('id', orderId)
    .eq('shop_id', shopId)
    .in(
      'payment_method',
      [
        'cash_on_pickup',
        'cash_on_delivery',
      ]
    )
    .neq('status', 'rejected')
    .neq('status', 'cancelled')
    .neq('payment_status', 'paid')
    .select('id')
    .maybeSingle();

  if (error) {
    return {
      error: error.message,
    };
  }

  /*
   * ممكن ضغط الزر مرتين بسرعة.
   * نعيد قراءة الطلب حتى تبقى العملية آمنة.
   */
  if (!data) {
    const refreshed =
      await getOrderForVendor(
        supabaseAdmin,
        shopId,
        orderId,
        {
          includeUnpaidOnline: true,
        }
      );

    if (
      refreshed?.paymentStatus ===
      'paid'
    ) {
      return {
        order: refreshed,
        alreadyPaid: true,
      };
    }

    return {
      error:
        'Cash payment could not be confirmed',
    };
  }

  return {
    order:
      await getOrderForVendor(
        supabaseAdmin,
        shopId,
        orderId,
        {
          includeUnpaidOnline: true,
        }
      ),

    alreadyPaid: false,
  };
}


async function confirmCashRefundForVendor(
  supabaseAdmin,
  shopId,
  orderId
) {
  const existing =
    await getOrderForVendor(
      supabaseAdmin,
      shopId,
      orderId,
      {
        includeUnpaidOnline: true,
      }
    );

  if (!existing) {
    return {
      error: 'Order not found',
    };
  }

  const cashMethods = new Set([
    'cash_on_pickup',
    'cash_on_delivery',
  ]);

  if (
    !cashMethods.has(
      existing.paymentMethod
    )
  ) {
    return {
      error:
        'Only cash payments can be refunded using this action',
    };
  }

  if (
    existing.paymentStatus !== 'paid'
  ) {
    return {
      error:
        'Cash payment has not been confirmed yet',
    };
  }

  if (
  existing.status !== 'completed'
) {
  return {
    error:
      'Cash can be refunded only after the order is completed',
  };
}

  /*
   * العملية نُفذت سابقًا.
   */
  if (
    existing.refundStatus ===
    'refunded'
  ) {
    return {
      order: existing,
      alreadyRefunded: true,
    };
  }

  if (
    existing.refundStatus ===
    'pending'
  ) {
    return {
      error:
        'A refund is already being processed',
    };
  }

  const now =
    new Date().toISOString();

  const {
    data,
    error,
  } = await supabaseAdmin
    .from('vendor_orders')
    .update({
      refund_status:
        'refunded',

      refund_transaction_ref:
        null,

      refund_response_code:
        null,

      refund_response_message:
        'Cash refunded by vendor',

      refunded_at:
        now,

      updated_at:
        now,
    })
    .eq('id', orderId)
    .eq('shop_id', shopId)
    .in(
      'payment_method',
      [
        'cash_on_pickup',
        'cash_on_delivery',
      ]
    )
    .eq(
      'payment_status',
      'paid'
    )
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
    return {
      error: error.message,
    };
  }

  /*
   * حماية من ضغط الزر مرتين.
   */
  if (!data) {
    const refreshed =
      await getOrderForVendor(
        supabaseAdmin,
        shopId,
        orderId,
        {
          includeUnpaidOnline: true,
        }
      );

    if (
      refreshed?.refundStatus ===
      'refunded'
    ) {
      return {
        order: refreshed,
        alreadyRefunded: true,
      };
    }

    return {
      error:
        'Cash refund could not be confirmed',
    };
  }

  return {
    order:
      await getOrderForVendor(
        supabaseAdmin,
        shopId,
        orderId,
        {
          includeUnpaidOnline: true,
        }
      ),

    alreadyRefunded: false,
  };
}

async function updateOrderStatusForVendor(
  supabaseAdmin,
  vendorProfileId,
  shopId,
  orderId,
  body = {}
) {
  const status =
    normalizeStatus(
      body.status
    );

  if (!status) {
    return {
      error:
        'Invalid order status',
    };
  }

  if (
    status === 'cancelled'
  ) {
    return {
      error:
        'Vendor cannot mark an order as cancelled. Use rejected when declining a pending order.',
    };
  }

  const existing =
  await getOrderForVendor(
    supabaseAdmin,
    shopId,
    orderId,
    {
      includeUnpaidOnline: true,
    }
  );

  if (!existing) {
    return {
      error:
        'Order not found',
    };
  }


  if (
  existing.paymentMethod === 'online' &&
  existing.paymentStatus !== 'paid'
) {
  return {
    error:
      'Online payment has not been completed yet',
  };
}

const isCashOrder =
  existing.paymentMethod ===
    'cash_on_pickup' ||
  existing.paymentMethod ===
    'cash_on_delivery';

if (
  status === 'completed' &&
  isCashOrder &&
  existing.paymentStatus !== 'paid'
) {
  return {
    error:
      'Confirm that the cash payment was received before completing the order',
  };
}




if (
  status === 'rejected' &&
  existing.paymentMethod === 'online' &&
  existing.paymentStatus === 'paid' &&
  existing.refundStatus !== 'refunded'
) {
  return {
    error:
      'Paid online orders must be refunded before rejection',
  };
}

  const reason = text(
    body.reason ??
    body.rejection_reason ??
    body.rejectionReason
  );

  if (
    status === 'rejected' &&
    !reason
  ) {
    return {
      error:
        'Rejection reason is required',
    };
  }

  const {
    data,
    error,
  } = await supabaseAdmin.rpc(
    'set_vendor_order_status',
    {
      p_order_id:
        orderId,

      p_actor_profile_id:
        vendorProfileId,

      p_actor_type:
        'vendor',

      p_new_status:
        status,

      p_reason:
        reason || null,
    }
  );

  if (error) {
    return {
      error: error.message,
    };
  }

  const updatedOrderId =
    data?.order_id ??
    data?.orderId ??
    data?.id ??
    orderId;

  return {
    order:
      await getOrderForVendor(
        supabaseAdmin,
        shopId,
        updatedOrderId
      ),
  };
}

async function countOpenOrdersForVendor(
  supabaseAdmin,
  shopId
) {
  const { data, error } = await supabaseAdmin
    .from('vendor_orders')
    .select(
      'id,payment_method,payment_status'
    )
    .eq('shop_id', shopId)
    .in('status', [
      'pending',
      'accepted',
      'preparing',
      'ready',
      'out_for_delivery',
    ]);

  if (error) throw error;

  return (data || []).filter(
    (row) =>
      row.payment_method !== 'online' ||
      row.payment_status === 'paid'
  ).length;
}

module.exports = {
  ORDER_STATUSES,
  FULFILLMENT_TYPES,
  PAYMENT_METHODS,

  mapOrderRow,
  mapOrderItemRow,

  createCustomerOrder,
  listOrdersForCustomer,
  getOrderForCustomer,
  cancelOrderForCustomer,

  listOrdersForVendor,
  getOrderForVendor,
  confirmCashPaymentForVendor,
  confirmCashRefundForVendor,
  updateOrderStatusForVendor,
  countOpenOrdersForVendor,
};