function text(value) {
  return String(value ?? '').trim();
}

function normalizeRating(value) {
  const rating = Number(value);

  if (
    !Number.isInteger(rating) ||
    rating < 1 ||
    rating > 5
  ) {
    return null;
  }

  return rating;
}

function normalizeComment(value) {
  const comment = text(value);

  return comment || null;
}

function validateComment(comment) {
  if (
    comment &&
    comment.length > 2000
  ) {
    return {
      error:
        'Review comment must not exceed 2000 characters',
    };
  }

  return {};
}

function mapShopReview(
  row,
  {
    orderNumber = null,
    customerName = '',
  } = {},
) {
  if (!row) {
    return null;
  }

  return {
    id: row.id,

    orderId:
      row.order_id,

    orderNumber,

    shopId:
      row.shop_id,

    customerProfileId:
      row.customer_profile_id,

    customerName,

    rating:
      Number(row.rating || 0),

    comment:
      row.comment || '',

    vendorReply:
      row.vendor_reply || '',

    vendorRepliedAt:
      row.vendor_replied_at || null,

    createdAt:
      row.created_at,

    updatedAt:
      row.updated_at,
  };
}

function mapProductReview(
  row,
  {
    orderNumber = null,
    customerName = '',
    orderItem = null,
  } = {},
) {
  if (!row) {
    return null;
  }

  return {
    id: row.id,

    orderId:
      row.order_id,

    orderNumber,

    orderItemId:
      row.order_item_id,

    shopId:
      row.shop_id,

    productId:
      row.product_id,

    productNameEn:
      orderItem?.product_name_en || '',

    productNameAr:
      orderItem?.product_name_ar || '',

    productImageUrl:
      orderItem?.product_image_url || '',

    customerProfileId:
      row.customer_profile_id,

    customerName,

    rating:
      Number(row.rating || 0),

    comment:
      row.comment || '',

    vendorReply:
      row.vendor_reply || '',

    vendorRepliedAt:
      row.vendor_replied_at || null,

    createdAt:
      row.created_at,

    updatedAt:
      row.updated_at,
  };
}

async function getCustomerOrder(
  supabaseAdmin,
  profileId,
  orderId,
) {
  const {
    data,
    error,
  } = await supabaseAdmin
    .from('vendor_orders')
    .select(
      [
        'id',
        'order_number',
        'shop_id',
        'customer_profile_id',
        'status',
        'created_at',
      ].join(','),
    )
    .eq('id', orderId)
    .eq(
      'customer_profile_id',
      profileId,
    )
    .maybeSingle();

  if (error) {
    throw error;
  }

  return data || null;
}

async function getOrderItems(
  supabaseAdmin,
  orderId,
) {
  const {
    data,
    error,
  } = await supabaseAdmin
    .from('vendor_order_items')
    .select(
      [
        'id',
        'order_id',
        'product_id',
        'product_name_en',
        'product_name_ar',
        'product_image_url',
        'unit_price',
        'quantity',
        'line_total',
        'created_at',
      ].join(','),
    )
    .eq('order_id', orderId)
    .order(
      'created_at',
      {
        ascending: true,
      },
    );

  if (error) {
    throw error;
  }

  return data || [];
}

/*
 * تقييمات المنتجات الموجودة في طلب محدد.
 * تقييم المحل لم يعد جزءًا من صفحة الطلب.
 */
async function getOrderReviewsForCustomer(
  supabaseAdmin,
  profileId,
  orderId,
) {
  const order =
    await getCustomerOrder(
      supabaseAdmin,
      profileId,
      orderId,
    );

  if (!order) {
    return {
      error:
        'Order not found',
    };
  }

  const items =
    await getOrderItems(
      supabaseAdmin,
      orderId,
    );

  let productReviewRows = [];

  if (items.length > 0) {
    const orderItemIds =
      items.map(
        (item) => item.id,
      );

    const {
      data,
      error,
    } = await supabaseAdmin
      .from(
        'vendor_product_reviews',
      )
      .select('*')
      .eq(
        'customer_profile_id',
        profileId,
      )
      .in(
        'order_item_id',
        orderItemIds,
      );

    if (error) {
      throw error;
    }

    productReviewRows =
      data || [];
  }

  const reviewByOrderItemId =
    new Map(
      productReviewRows.map(
        (review) => [
          review.order_item_id,
          review,
        ],
      ),
    );

  return {
    order: {
      id:
        order.id,

      orderNumber:
        Number(
          order.order_number,
        ),

      shopId:
        order.shop_id,

      status:
        order.status,

      canReview:
        order.status ===
        'completed',
    },

    products:
      items.map(
        (item) => ({
          orderItemId:
            item.id,

          productId:
            item.product_id,

          productNameEn:
            item.product_name_en ||
            '',

          productNameAr:
            item.product_name_ar ||
            '',

          productImageUrl:
            item.product_image_url ||
            '',

          quantity:
            Number(
              item.quantity || 0,
            ),

          review:
            mapProductReview(
              reviewByOrderItemId.get(
                item.id,
              ),
              {
                orderNumber:
                  Number(
                    order.order_number,
                  ),

                orderItem:
                  item,
              },
            ),
        }),
      ),
  };
}

/*
 * إنشاء أو تعديل تقييمات المنتجات فقط.
 * يكفي إرسال تقييم منتج واحد.
 */
async function upsertOrderReviewsForCustomer(
  supabaseAdmin,
  profileId,
  orderId,
  body = {},
) {
  const order =
    await getCustomerOrder(
      supabaseAdmin,
      profileId,
      orderId,
    );

  if (!order) {
    return {
      error:
        'Order not found',
    };
  }

  if (
    order.status !==
    'completed'
  ) {
    return {
      error:
        'Product reviews can be submitted only after the order is completed',
    };
  }

  const items =
    await getOrderItems(
      supabaseAdmin,
      orderId,
    );

  const itemsById =
    new Map(
      items.map(
        (item) => [
          item.id,
          item,
        ],
      ),
    );

  const productData =
    Array.isArray(
      body.products,
    )
      ? body.products
      : [];

  if (
    productData.length === 0
  ) {
    return {
      error:
        'At least one product review is required',
    };
  }

  const normalizedProductRows =
    [];

  const usedOrderItemIds =
    new Set();

  for (
    const review
    of productData
  ) {
    const orderItemId =
      text(
        review.order_item_id ??
        review.orderItemId,
      );

    if (!orderItemId) {
      return {
        error:
          'Order item id is required for every product review',
      };
    }

    if (
      usedOrderItemIds.has(
        orderItemId,
      )
    ) {
      return {
        error:
          'The same product cannot be reviewed twice in one request',
      };
    }

    usedOrderItemIds.add(
      orderItemId,
    );

    const orderItem =
      itemsById.get(
        orderItemId,
      );

    if (!orderItem) {
      return {
        error:
          'A reviewed product does not belong to this order',
      };
    }

    if (
      !orderItem.product_id
    ) {
      return {
        error:
          'This product can no longer be reviewed',
      };
    }

    const rating =
      normalizeRating(
        review.rating,
      );

    if (!rating) {
      return {
        error:
          'Product rating must be an integer from 1 to 5',
      };
    }

    const comment =
      normalizeComment(
        review.comment,
      );

    const validation =
      validateComment(
        comment,
      );

    if (validation.error) {
      return validation;
    }

    normalizedProductRows.push({
      order_id:
        order.id,

      order_item_id:
        orderItem.id,

      shop_id:
        order.shop_id,

      product_id:
        orderItem.product_id,

      customer_profile_id:
        profileId,

      rating,

      comment,
    });
  }

  const {
    error,
  } = await supabaseAdmin
    .from(
      'vendor_product_reviews',
    )
    .upsert(
      normalizedProductRows,
      {
        onConflict:
          'order_item_id',
      },
    );

  if (error) {
    return {
      error:
        error.message,
    };
  }

  return getOrderReviewsForCustomer(
    supabaseAdmin,
    profileId,
    orderId,
  );
}


/*
 * حذف تقييم منتج واحد من طلب المستخدم.
 */
async function deleteProductReviewForCustomer(
  supabaseAdmin,
  profileId,
  orderId,
  orderItemId,
) {
  const normalizedOrderId =
    text(orderId);

  const normalizedOrderItemId =
    text(orderItemId);

  if (!normalizedOrderId) {
    return {
      error:
        'Order id is required',
    };
  }

  if (!normalizedOrderItemId) {
    return {
      error:
        'Order item id is required',
    };
  }

  /*
   * نتأكد أن الطلب يخص المستخدم الحالي.
   */
  const order =
    await getCustomerOrder(
      supabaseAdmin,
      profileId,
      normalizedOrderId,
    );

  if (!order) {
    return {
      error:
        'Order not found',
    };
  }

  const {
    data,
    error,
  } = await supabaseAdmin
    .from(
      'vendor_product_reviews',
    )
    .delete()
    .eq(
      'order_id',
      normalizedOrderId,
    )
    .eq(
      'order_item_id',
      normalizedOrderItemId,
    )
    .eq(
      'customer_profile_id',
      profileId,
    )
    .select('id')
    .maybeSingle();

  if (error) {
    return {
      error:
        error.message,
    };
  }

  if (!data) {
    return {
      error:
        'Product review not found',
    };
  }

  return {
    deleted:
      true,

    deletedReviewId:
      data.id,

    orderId:
      normalizedOrderId,

    orderItemId:
      normalizedOrderItemId,
  };
}

function calculateSummary(
  rows,
) {
  const ratings = (
    rows || []
  )
    .map(
      (row) =>
        Number(row.rating),
    )
    .filter(
      (rating) =>
        Number.isFinite(
          rating,
        ),
    );

  if (
    ratings.length === 0
  ) {
    return {
      reviewCount: 0,
      averageRating: 0,
      ratingCounts: {
        1: 0,
        2: 0,
        3: 0,
        4: 0,
        5: 0,
      },
    };
  }

  const total =
    ratings.reduce(
      (
        sum,
        rating,
      ) =>
        sum + rating,
      0,
    );

  const ratingCounts = {
    1: 0,
    2: 0,
    3: 0,
    4: 0,
    5: 0,
  };

  for (
    const rating
    of ratings
  ) {
    if (
      ratingCounts[rating] !==
      undefined
    ) {
      ratingCounts[rating] +=
        1;
    }
  }

  return {
    reviewCount:
      ratings.length,

    averageRating:
      Number(
        (
          total /
          ratings.length
        ).toFixed(2),
      ),

    ratingCounts,
  };
}

/*
 * ملخص تقييمات محل محدد:
 * المتوسط، العدد وعدد كل نجمة.
 */
async function getShopReviewsSummary(
  supabaseAdmin,
  shopId,
) {
  const normalizedShopId =
    text(shopId);

  if (!normalizedShopId) {
    return {
      error:
        'Shop id is required',
    };
  }

  const {
    data,
    error,
  } = await supabaseAdmin
    .from(
      'vendor_shop_reviews',
    )
    .select('rating')
    .eq(
      'shop_id',
      normalizedShopId,
    );

  if (error) {
    throw error;
  }

  return calculateSummary(
    data || [],
  );
}


/*
 * جلب جميع تقييمات محل محدد للعامة.
 *
 * تشمل تقييمات:
 * - visitor
 * - family
 * - student
 *
 * لا يوجد فلترة حسب الدور.
 */
async function listPublicShopReviews(
  supabaseAdmin,
  shopId,
  {
    limit = 50,
  } = {},
) {
  const normalizedShopId =
    text(shopId);

  if (!normalizedShopId) {
    return {
      error:
        'Shop id is required',
    };
  }

  const parsedLimit =
    Number.parseInt(
      limit,
      10,
    );

  const normalizedLimit =
    Number.isInteger(parsedLimit)
      ? Math.min(
          Math.max(
            parsedLimit,
            1,
          ),
          100,
        )
      : 50;

  const {
    data: reviewRows,
    error: reviewsError,
  } = await supabaseAdmin
    .from(
      'vendor_shop_reviews',
    )
    .select(
      [
        'id',
        'shop_id',
        'customer_profile_id',
        'rating',
        'comment',
        'vendor_reply',
        'vendor_replied_at',
        'created_at',
        'updated_at',
      ].join(','),
    )
    .eq(
      'shop_id',
      normalizedShopId,
    )
    .order(
      'updated_at',
      {
        ascending: false,
      },
    )
    .limit(
      normalizedLimit,
    );

  if (reviewsError) {
    throw reviewsError;
  }

  const reviews =
    reviewRows || [];

  const customerIds = [
    ...new Set(
      reviews
        .map(
          (review) =>
            review.customer_profile_id,
        )
        .filter(Boolean),
    ),
  ];

  let profiles = [];

  if (customerIds.length > 0) {
    const {
      data,
      error,
    } = await supabaseAdmin
      .from(
        'profiles',
      )
      .select(
        'id,full_name,role',
      )
      .in(
        'id',
        customerIds,
      );

    if (error) {
      throw error;
    }

    profiles =
      data || [];
  }

  const profilesById =
    new Map(
      profiles.map(
        (profile) => [
          profile.id,
          profile,
        ],
      ),
    );

  return {
    reviews:
      reviews.map(
        (review) => {
          const profile =
            profilesById.get(
              review.customer_profile_id,
            );

          return {
            id:
              review.id,

            customerName:
              profile?.full_name ||
              'Visitor',

            customerRole:
              profile?.role ||
              'visitor',

            rating:
              Number(
                review.rating || 0,
              ),

            comment:
              review.comment || '',

            vendorReply:
              review.vendor_reply || '',

            vendorRepliedAt:
              review.vendor_replied_at ||
              null,

            createdAt:
              review.created_at,

            updatedAt:
              review.updated_at,
          };
        },
      ),

    reviewCount:
      reviews.length,
  };
}

async function getShopExists(
  supabaseAdmin,
  shopId,
) {
  const {
    data,
    error,
  } = await supabaseAdmin
    .from(
      'vendor_shops',
    )
    .select('id')
    .eq(
      'id',
      shopId,
    )
    .maybeSingle();

  if (error) {
    throw error;
  }

  return Boolean(data);
}

async function getLatestCompletedShopOrder(
  supabaseAdmin,
  profileId,
  shopId,
) {
  const {
    data,
    error,
  } = await supabaseAdmin
    .from(
      'vendor_orders',
    )
    .select(
      [
        'id',
        'order_number',
        'shop_id',
        'customer_profile_id',
        'status',
        'created_at',
      ].join(','),
    )
    .eq(
      'customer_profile_id',
      profileId,
    )
    .eq(
      'shop_id',
      shopId,
    )
    .eq(
      'status',
      'completed',
    )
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

async function getExistingCustomerShopReview(
  supabaseAdmin,
  profileId,
  shopId,
) {
  const {
    data,
    error,
  } = await supabaseAdmin
    .from(
      'vendor_shop_reviews',
    )
    .select('*')
    .eq(
      'shop_id',
      shopId,
    )
    .eq(
      'customer_profile_id',
      profileId,
    )
    .maybeSingle();

  if (error) {
    throw error;
  }

  return data || null;
}

/*
 * يجلب للمستخدم:
 * - متوسط وعدد تقييمات المحل.
 * - تقييمه السابق.
 * - هل يحق له تقييم المحل.
 *
 * يحق له التقييم فقط إذا كان لديه
 * طلب مكتمل من نفس المحل.
 */
/*
 * يجلب للمستخدم:
 * - متوسط وعدد تقييمات المحل.
 * - تقييمه السابق.
 * - هل لديه طلب مكتمل من المحل.
 *
 * أي مستخدم مسجل دخوله يستطيع التقييم،
 * حتى لو لم يكن لديه طلب.
 */
async function getShopReviewForCustomer(
  supabaseAdmin,
  profileId,
  shopId,
) {
  const normalizedShopId =
    text(shopId);

  if (!normalizedShopId) {
    return {
      error:
        'Shop id is required',
    };
  }

  const shopExists =
    await getShopExists(
      supabaseAdmin,
      normalizedShopId,
    );

  if (!shopExists) {
    return {
      error:
        'Shop not found',
    };
  }

  const [
    existingReview,
    latestCompletedOrder,
    summary,
  ] = await Promise.all([
    getExistingCustomerShopReview(
      supabaseAdmin,
      profileId,
      normalizedShopId,
    ),

    getLatestCompletedShopOrder(
      supabaseAdmin,
      profileId,
      normalizedShopId,
    ),

    getShopReviewsSummary(
      supabaseAdmin,
      normalizedShopId,
    ),
  ]);

  return {
    shopId:
      normalizedShopId,

    /*
     * هذا المسار محمي بـ requireCustomer،
     * لذلك المستخدم مسجل دخوله ويحق له التقييم.
     */
    canReview:
      true,

    /*
     * نحتفظ بهذه المعلومة حتى نقدر
     * نعرض Verified purchase لاحقًا.
     */
    hasCompletedOrder:
      Boolean(
        latestCompletedOrder,
      ),

    completedOrderId:
      latestCompletedOrder?.id ||
      null,

    completedOrderNumber:
      latestCompletedOrder
        ? Number(
            latestCompletedOrder
              .order_number,
          )
        : null,

    review:
      mapShopReview(
        existingReview,
      ),

    summary,
  };
}

/*
 * إنشاء أو تعديل تقييم المحل.
 *
 * عند أول تقييم:
 * نربطه بآخر طلب مكتمل.
 *
 * عند التعديل:
 * نحدّث النجوم والتعليق فقط،
 * ولا نغيّر order_id.
 */
/*
 * إنشاء أو تعديل تقييم المحل.
 *
 * أي مستخدم مسجل دخوله يستطيع التقييم.
 *
 * إذا كان لديه طلب مكتمل:
 * نربط التقييم بآخر طلب مكتمل.
 *
 * إذا لم يكن لديه طلب:
 * نخزن order_id بقيمة null.
 */
async function upsertShopReviewForCustomer(
  supabaseAdmin,
  profileId,
  shopId,
  body = {},
) {
  const normalizedShopId =
    text(shopId);

  if (!normalizedShopId) {
    return {
      error:
        'Shop id is required',
    };
  }

  const rating =
    normalizeRating(
      body.rating,
    );

  if (!rating) {
    return {
      error:
        'Shop rating must be an integer from 1 to 5',
    };
  }

  const comment =
    normalizeComment(
      body.comment,
    );

  const validation =
    validateComment(
      comment,
    );

  if (validation.error) {
    return validation;
  }

  const shopExists =
    await getShopExists(
      supabaseAdmin,
      normalizedShopId,
    );

  if (!shopExists) {
    return {
      error:
        'Shop not found',
    };
  }

  const [
    existingReview,
    latestCompletedOrder,
  ] = await Promise.all([
    getExistingCustomerShopReview(
      supabaseAdmin,
      profileId,
      normalizedShopId,
    ),

    getLatestCompletedShopOrder(
      supabaseAdmin,
      profileId,
      normalizedShopId,
    ),
  ]);

  /*
   * إذا كان لديه تقييم سابق،
   * نعدل نفس السجل فقط.
   */
  if (existingReview) {
    const {
      data,
      error,
    } = await supabaseAdmin
      .from(
        'vendor_shop_reviews',
      )
      .update({
        rating,
        comment,
      })
      .eq(
        'id',
        existingReview.id,
      )
      .eq(
        'shop_id',
        normalizedShopId,
      )
      .eq(
        'customer_profile_id',
        profileId,
      )
      .select('*')
      .maybeSingle();

    if (error) {
      return {
        error:
          error.message,
      };
    }

    if (!data) {
      return {
        error:
          'Shop review not found',
      };
    }
  } else {
    /*
     * إذا كان لديه طلب مكتمل نربط التقييم به.
     * غير ذلك نخزن order_id بقيمة null.
     */
    const {
      error,
    } = await supabaseAdmin
      .from(
        'vendor_shop_reviews',
      )
      .insert({
        order_id:
          latestCompletedOrder?.id ||
          null,

        shop_id:
          normalizedShopId,

        customer_profile_id:
          profileId,

        rating,

        comment,
      });

    if (error) {
      return {
        error:
          error.message,
      };
    }
  }

  return getShopReviewForCustomer(
    supabaseAdmin,
    profileId,
    normalizedShopId,
  );
}

/*
 * حذف تقييم المستخدم الحالي للمحل.
 */
async function deleteShopReviewForCustomer(
  supabaseAdmin,
  profileId,
  shopId,
) {
  const normalizedShopId =
    text(shopId);

  if (!normalizedShopId) {
    return {
      error:
        'Shop id is required',
    };
  }

  const {
    data,
    error,
  } = await supabaseAdmin
    .from(
      'vendor_shop_reviews',
    )
    .delete()
    .eq(
      'shop_id',
      normalizedShopId,
    )
    .eq(
      'customer_profile_id',
      profileId,
    )
    .select('id')
    .maybeSingle();

  if (error) {
    return {
      error:
        error.message,
    };
  }

  if (!data) {
    return {
      error:
        'Shop review not found',
    };
  }

  const summary =
    await getShopReviewsSummary(
      supabaseAdmin,
      normalizedShopId,
    );

  return {
    deleted: true,
    deletedReviewId:
      data.id,
    summary,
  };
}

async function getVendorReviewsSummary(
  supabaseAdmin,
  shopId,
) {
  const [
    shopResult,
    productResult,
  ] = await Promise.all([
    supabaseAdmin
      .from(
        'vendor_shop_reviews',
      )
      .select('rating')
      .eq('shop_id', shopId),

    supabaseAdmin
      .from(
        'vendor_product_reviews',
      )
      .select('rating')
      .eq('shop_id', shopId),
  ]);

  if (shopResult.error) {
    throw shopResult.error;
  }

  if (productResult.error) {
    throw productResult.error;
  }

  const shopSummary =
    calculateSummary(
      shopResult.data || [],
    );

  const productSummary =
    calculateSummary(
      productResult.data || [],
    );

  return {
    shop:
      shopSummary,

    products:
      productSummary,

    totalReviews:
      shopSummary.reviewCount +
      productSummary.reviewCount,
  };
}

async function loadReviewRelations(
  supabaseAdmin,
  shopReviews,
  productReviews,
) {
  const allReviews = [
    ...(shopReviews || []),
    ...(productReviews || []),
  ];

  const orderIds = [
    ...new Set(
      allReviews
        .map(
          (review) =>
            review.order_id,
        )
        .filter(Boolean),
    ),
  ];

  const customerIds = [
    ...new Set(
      allReviews
        .map(
          (review) =>
            review
              .customer_profile_id,
        )
        .filter(Boolean),
    ),
  ];

  const orderItemIds = [
    ...new Set(
      (productReviews || [])
        .map(
          (review) =>
            review.order_item_id,
        )
        .filter(Boolean),
    ),
  ];

  let orders = [];
  let customers = [];
  let orderItems = [];

  if (orderIds.length > 0) {
    const {
      data,
      error,
    } = await supabaseAdmin
      .from('vendor_orders')
      .select(
        'id,order_number',
      )
      .in('id', orderIds);

    if (error) {
      throw error;
    }

    orders = data || [];
  }

  if (customerIds.length > 0) {
    const {
      data,
      error,
    } = await supabaseAdmin
      .from('profiles')
      .select(
        'id,full_name',
      )
      .in(
        'id',
        customerIds,
      );

    if (error) {
      throw error;
    }

    customers = data || [];
  }

  if (
    orderItemIds.length > 0
  ) {
    const {
      data,
      error,
    } = await supabaseAdmin
      .from(
        'vendor_order_items',
      )
      .select(
        [
          'id',
          'product_name_en',
          'product_name_ar',
          'product_image_url',
        ].join(','),
      )
      .in(
        'id',
        orderItemIds,
      );

    if (error) {
      throw error;
    }

    orderItems =
      data || [];
  }

  return {
    ordersById:
      new Map(
        orders.map(
          (order) => [
            order.id,
            order,
          ],
        ),
      ),

    customersById:
      new Map(
        customers.map(
          (customer) => [
            customer.id,
            customer,
          ],
        ),
      ),

    orderItemsById:
      new Map(
        orderItems.map(
          (item) => [
            item.id,
            item,
          ],
        ),
      ),
  };
}

async function listReviewsForVendor(
  supabaseAdmin,
  shopId,
  {
    type = 'all',
    rating,
  } = {},
) {
  const normalizedType =
    text(type).toLowerCase() ||
    'all';

  if (
    ![
      'all',
      'shop',
      'product',
    ].includes(
      normalizedType,
    )
  ) {
    return {
      error:
        'Review type must be all, shop, or product',
    };
  }

  let normalizedRating = null;

  if (
    rating !== undefined &&
    rating !== null &&
    text(rating) !== ''
  ) {
    normalizedRating =
      normalizeRating(
        rating,
      );

    if (!normalizedRating) {
      return {
        error:
          'Rating filter must be from 1 to 5',
      };
    }
  }

  let shopReviews = [];
  let productReviews = [];

  if (
    normalizedType === 'all' ||
    normalizedType === 'shop'
  ) {
    let query =
      supabaseAdmin
        .from(
          'vendor_shop_reviews',
        )
        .select('*')
        .eq(
          'shop_id',
          shopId,
        )
        .order(
          'created_at',
          {
            ascending: false,
          },
        )
        .limit(200);

    if (normalizedRating) {
      query = query.eq(
        'rating',
        normalizedRating,
      );
    }

    const {
      data,
      error,
    } = await query;

    if (error) {
      throw error;
    }

    shopReviews =
      data || [];
  }

  if (
    normalizedType === 'all' ||
    normalizedType === 'product'
  ) {
    let query =
      supabaseAdmin
        .from(
          'vendor_product_reviews',
        )
        .select('*')
        .eq(
          'shop_id',
          shopId,
        )
        .order(
          'created_at',
          {
            ascending: false,
          },
        )
        .limit(200);

    if (normalizedRating) {
      query = query.eq(
        'rating',
        normalizedRating,
      );
    }

    const {
      data,
      error,
    } = await query;

    if (error) {
      throw error;
    }

    productReviews =
      data || [];
  }

  const relations =
    await loadReviewRelations(
      supabaseAdmin,
      shopReviews,
      productReviews,
    );

  return {
    shopReviews:
      shopReviews.map(
        (review) => {
          const order =
            relations.ordersById.get(
              review.order_id,
            );

          const customer =
            relations
              .customersById
              .get(
                review
                  .customer_profile_id,
              );

          return mapShopReview(
            review,
            {
              orderNumber:
                order
                  ?.order_number ??
                null,

              customerName:
                customer
                  ?.full_name ||
                '',
            },
          );
        },
      ),

    productReviews:
      productReviews.map(
        (review) => {
          const order =
            relations.ordersById.get(
              review.order_id,
            );

          const customer =
            relations
              .customersById
              .get(
                review
                  .customer_profile_id,
              );

          const orderItem =
            relations
              .orderItemsById
              .get(
                review
                  .order_item_id,
              );

          return mapProductReview(
            review,
            {
              orderNumber:
                order
                  ?.order_number ??
                null,

              customerName:
                customer
                  ?.full_name ||
                '',

              orderItem,
            },
          );
        },
      ),
  };
}

async function replyToReview(
  supabaseAdmin,
  table,
  shopId,
  reviewId,
  reply,
) {
  const normalizedReply =
    normalizeComment(
      reply,
    );

  const validation =
    validateComment(
      normalizedReply,
    );

  if (validation.error) {
    return validation;
  }

  const {
    data,
    error,
  } = await supabaseAdmin
    .from(table)
    .update({
      vendor_reply:
        normalizedReply,
    })
    .eq('id', reviewId)
    .eq('shop_id', shopId)
    .select('*')
    .maybeSingle();

  if (error) {
    return {
      error:
        error.message,
    };
  }

  if (!data) {
    return {
      error:
        'Review not found',
    };
  }

  return {
    review: data,
  };
}

async function replyToShopReviewForVendor(
  supabaseAdmin,
  shopId,
  reviewId,
  reply,
) {
  return replyToReview(
    supabaseAdmin,
    'vendor_shop_reviews',
    shopId,
    reviewId,
    reply,
  );
}

async function replyToProductReviewForVendor(
  supabaseAdmin,
  shopId,
  reviewId,
  reply,
) {
  return replyToReview(
    supabaseAdmin,
    'vendor_product_reviews',
    shopId,
    reviewId,
    reply,
  );
}
/*
 * جلب تقييمات منتج محدد للعامة.
 *
 * يرجع:
 * - متوسط التقييم
 * - عدد التقييمات
 * - توزيع النجوم
 * - أسماء الزبائن وتعليقاتهم
 * - رد الفندور إن وجد
 */
async function listPublicProductReviews(
  supabaseAdmin,
  productId,
  {
    limit = 50,
  } = {},
) {
  const normalizedProductId =
    text(productId);

  if (!normalizedProductId) {
    return {
      error:
        'Product id is required',
    };
  }

  /*
   * نتأكد أن المنتج موجود.
   */
  const {
    data: product,
    error: productError,
  } = await supabaseAdmin
    .from('vendor_products')
    .select(
      [
        'id',
        'shop_id',
        'name_en',
        'name_ar',
      ].join(','),
    )
    .eq(
      'id',
      normalizedProductId,
    )
    .maybeSingle();

  if (productError) {
    throw productError;
  }

  if (!product) {
    return {
      error:
        'Product not found',
    };
  }

  const parsedLimit =
    Number.parseInt(
      limit,
      10,
    );

  const normalizedLimit =
    Number.isInteger(parsedLimit)
      ? Math.min(
          Math.max(
            parsedLimit,
            1,
          ),
          100,
        )
      : 50;

  /*
   * نجلب جميع النجوم لحساب المتوسط الصحيح،
   * ونحدد فقط عدد التقييمات الظاهرة.
   */
  const [
    ratingsResult,
    reviewsResult,
  ] = await Promise.all([
    supabaseAdmin
      .from(
        'vendor_product_reviews',
      )
      .select('rating')
      .eq(
        'product_id',
        normalizedProductId,
      ),

    supabaseAdmin
      .from(
        'vendor_product_reviews',
      )
      .select(
        [
          'id',
          'order_id',
          'order_item_id',
          'shop_id',
          'product_id',
          'customer_profile_id',
          'rating',
          'comment',
          'vendor_reply',
          'vendor_replied_at',
          'created_at',
          'updated_at',
        ].join(','),
      )
      .eq(
        'product_id',
        normalizedProductId,
      )
      .order(
        'updated_at',
        {
          ascending: false,
        },
      )
      .limit(
        normalizedLimit,
      ),
  ]);

  if (ratingsResult.error) {
    throw ratingsResult.error;
  }

  if (reviewsResult.error) {
    throw reviewsResult.error;
  }

  const reviewRows =
    reviewsResult.data || [];

  const customerIds = [
    ...new Set(
      reviewRows
        .map(
          (review) =>
            review.customer_profile_id,
        )
        .filter(Boolean),
    ),
  ];

  let profiles = [];

  if (customerIds.length > 0) {
    const {
      data,
      error,
    } = await supabaseAdmin
      .from('profiles')
      .select(
        'id,full_name,role',
      )
      .in(
        'id',
        customerIds,
      );

    if (error) {
      throw error;
    }

    profiles = data || [];
  }

  const profilesById =
    new Map(
      profiles.map(
        (profile) => [
          profile.id,
          profile,
        ],
      ),
    );

  return {
    product: {
      id:
        product.id,

      shopId:
        product.shop_id,

      nameEn:
        product.name_en || '',

      nameAr:
        product.name_ar || '',
    },

    summary:
      calculateSummary(
        ratingsResult.data || [],
      ),

    reviews:
      reviewRows.map(
        (review) => {
          const profile =
            profilesById.get(
              review.customer_profile_id,
            );

          return {
            id:
              review.id,

            customerName:
              profile?.full_name ||
              'Visitor',

            customerRole:
              profile?.role ||
              'visitor',

            rating:
              Number(
                review.rating || 0,
              ),

            comment:
              review.comment || '',

            vendorReply:
              review.vendor_reply || '',

            vendorRepliedAt:
              review.vendor_replied_at ||
              null,

            verifiedPurchase:
              true,

            createdAt:
              review.created_at,

            updatedAt:
              review.updated_at,
          };
        },
      ),
  };
}
module.exports = {
  mapShopReview,
  mapProductReview,

  getOrderReviewsForCustomer,
  upsertOrderReviewsForCustomer,

  getShopReviewsSummary,
  getShopReviewForCustomer,
  upsertShopReviewForCustomer,

  getVendorReviewsSummary,
  listReviewsForVendor,

  replyToShopReviewForVendor,
  replyToProductReviewForVendor,
  listPublicShopReviews,
  listPublicProductReviews,

  deleteShopReviewForCustomer,
  deleteProductReviewForCustomer,
};