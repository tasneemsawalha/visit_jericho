const {
  getQuizAnalytics,
} = require(
  './quizAnalyticsService'
);


function groupByDay(
  rows,
  dateField = 'created_at',
  days = 7
) {
  const buckets = {};
  const now = new Date();

  for (let i = days - 1; i >= 0; i--) {
    const date = new Date(now);

    date.setDate(
      date.getDate() - i
    );

    const key =
      date.toISOString().slice(0, 10);

    buckets[key] = 0;
  }

  for (const row of rows || []) {
    const raw = row[dateField];

    if (!raw) {
      continue;
    }

    const key =
      String(raw).slice(0, 10);

    if (
      Object.prototype.hasOwnProperty.call(
        buckets,
        key
      )
    ) {
      buckets[key] += 1;
    }
  }

  return Object.entries(
    buckets
  ).map(
    ([date, count]) => ({
      date,
      count,
    })
  );
}

function countByField(
  rows,
  field
) {
  const counts = {};

  for (const row of rows || []) {
    const key =
      row[field] ?? 'unknown';

    counts[key] =
      (counts[key] || 0) + 1;
  }

  return Object.entries(
    counts
  ).map(
    ([label, count]) => ({
      label,
      count,
    })
  );
}



function countRoles(rows) {
  const orderedRoles = [
    'visitor',
    'student',
    'family',
    'guide',
    'vendor',
    'admin',
  ];

  const counts = {};

  for (const row of rows || []) {
    const role = String(row?.role || 'unknown')
      .trim()
      .toLowerCase();

    counts[role] = (counts[role] || 0) + 1;
  }

  const extraRoles = Object.keys(counts)
    .filter((role) => !orderedRoles.includes(role))
    .sort();

  return [
    ...orderedRoles,
    ...extraRoles,
  ]
    .filter((role) => (counts[role] || 0) > 0)
    .map((role) => ({
      label: role,
      count: counts[role] || 0,
    }));
}


function countOrderStatuses(rows) {
  const orderedStatuses = [
    'pending',
    'accepted',
    'preparing',
    'ready',
    'out_for_delivery',
    'completed',
    'rejected',
    'cancelled',
  ];

  const counts = {};

  for (const row of rows || []) {
    let status = String(
      row.status || 'unknown'
    )
      .trim()
      .toLowerCase();

    // توحيد الطريقتين المحتملتين للكتابة.
    if (status === 'canceled') {
      status = 'cancelled';
    }

    counts[status] =
      (counts[status] || 0) + 1;
  }

  const extraStatuses =
    Object.keys(counts).filter(
      (status) =>
        !orderedStatuses.includes(status)
    );

  return [
    ...orderedStatuses,
    ...extraStatuses,
  ].map((status) => ({
    label: status,
    count: counts[status] || 0,
  }));
}

/*
 * توحيد الأرقام المالية إلى منزلتين عشريتين.
 */
function money(value) {
  const number =
    Number(value);

  if (!Number.isFinite(number)) {
    return 0;
  }

  return Math.round(
    number * 100
  ) / 100;
}

function calculateAdminCommission({
  shops = [],
  orders = [],
}) {
  const commissionRateByShop =
    new Map();

  for (const shop of shops) {
    const rate =
      Number(shop.commission_rate);

    if (
      Number.isFinite(rate) &&
      rate > 0 &&
      rate <= 1
    ) {
      commissionRateByShop.set(
        shop.id,
        rate
      );
    }
  }

  const grossBalanceByShop =
    new Map();

  for (const order of orders) {
    const shopId = order.shop_id;

    if (
      !shopId ||
      !commissionRateByShop.has(shopId)
    ) {
      continue;
    }

    const amount =
      money(order.total);

    let grossBalance =
      grossBalanceByShop.get(shopId) ??
      0;

    if (
      order.payment_status === 'paid'
    ) {
      grossBalance += amount;
    }

    if (
      order.refund_status === 'refunded'
    ) {
      grossBalance -= amount;
    }

    grossBalanceByShop.set(
      shopId,
      money(grossBalance)
    );
  }

  let totalAdminCommission = 0;

  for (
    const [
      shopId,
      grossBalance,
    ] of grossBalanceByShop.entries()
  ) {
    const commissionRate =
      commissionRateByShop.get(shopId) ??
      0;

    const shopCommission = money(
      Math.max(grossBalance, 0) *
        commissionRate
    );

    totalAdminCommission +=
      shopCommission;
  }

  return money(
    totalAdminCommission
  );
}

/*
 * تجهيز أيام الرسم:
 *
 * orders:
 * عدد الطلبات التي تم إنشاؤها في اليوم.
 *
 * received:
 * المبلغ الذي تم دفعه في اليوم.
 *
 * refunded:
 * المبلغ الذي تم استرجاعه في اليوم.
 *
 * net:
 * المقبوض - المسترجع.
 */
function groupOrdersRevenueByDay({
  createdOrders = [],
  paidOrders = [],
  refundedOrders = [],
  days = 7,
}) {
  const buckets = {};
  const now = new Date();

  for (let i = days - 1; i >= 0; i--) {
    const date =
      new Date(now);

    date.setDate(
      date.getDate() - i
    );

    const key =
      date.toISOString().slice(0, 10);

    buckets[key] = {
      date: key,
      orders: 0,
      received: 0,
      refunded: 0,
      net: 0,
    };
  }

  for (
    const order of createdOrders
  ) {
    if (!order.created_at) {
      continue;
    }

    const key =
      String(
        order.created_at
      ).slice(0, 10);

    if (buckets[key]) {
      buckets[key].orders += 1;
    }
  }

  for (
    const order of paidOrders
  ) {
    if (!order.paid_at) {
      continue;
    }

    const key =
      String(
        order.paid_at
      ).slice(0, 10);

    if (buckets[key]) {
      buckets[key].received =
        money(
          buckets[key].received +
          money(order.total)
        );
    }
  }

  for (
    const order of refundedOrders
  ) {
    if (!order.refunded_at) {
      continue;
    }

    const key =
      String(
        order.refunded_at
      ).slice(0, 10);

    if (buckets[key]) {
      buckets[key].refunded =
        money(
          buckets[key].refunded +
          money(order.total)
        );
    }
  }

  for (
    const bucket of Object.values(
      buckets
    )
  ) {
    bucket.received =
      money(bucket.received);

    bucket.refunded =
      money(bucket.refunded);

    bucket.net =
      money(
        bucket.received -
        bucket.refunded
      );
  }

  return Object.values(
    buckets
  );
}

function buildTopVendors({
  shops = [],
  eligibleOrders = [],
  orderItems = [],
  shopReviews = [],
  limit = 6,
}) {
  const shopsById = new Map(
    shops.map((shop) => [
      shop.id,
      shop,
    ])
  );

  const orderShopById = new Map(
    eligibleOrders.map((order) => [
      order.id,
      order.shop_id,
    ])
  );

  const soldByShop = {};

  for (const item of orderItems) {
    const shopId =
      orderShopById.get(
        item.order_id
      );

    if (!shopId) {
      continue;
    }

    const quantity =
      Number(item.quantity) || 0;

    soldByShop[shopId] =
      (soldByShop[shopId] || 0) +
      quantity;
  }

  const ratingsByShop = {};

  for (const review of shopReviews) {
    const shopId =
      review.shop_id;

    const rating =
      Number(review.rating);

    if (
      !shopId ||
      !Number.isFinite(rating)
    ) {
      continue;
    }

    if (!ratingsByShop[shopId]) {
      ratingsByShop[shopId] = {
        total: 0,
        count: 0,
      };
    }

    ratingsByShop[shopId].total +=
      rating;

    ratingsByShop[shopId].count +=
      1;
  }

  const topByProductsSold =
    Object.entries(soldByShop)
      .map(
        ([shopId, productsSold]) => {
          const shop =
            shopsById.get(shopId);

          return {
            shopId,

            shopName:
              shop?.name_en ||
              shop?.name_ar ||
              'Vendor shop',

            productsSold:
              Number(productsSold) || 0,
          };
        }
      )
      .filter(
  (item) =>
    shopsById.has(item.shopId) &&
    item.productsSold > 0
)
      .sort(
        (a, b) =>
          b.productsSold -
          a.productsSold
      )
      .slice(0, limit);

  const topByRating =
    Object.entries(ratingsByShop)
      .map(
        ([shopId, ratingData]) => {
          const shop =
            shopsById.get(shopId);

          const reviewCount =
            ratingData.count || 0;

          const averageRating =
            reviewCount > 0
              ? Number(
                  (
                    ratingData.total /
                    reviewCount
                  ).toFixed(2)
                )
              : 0;

          return {
            shopId,

            shopName:
              shop?.name_en ||
              shop?.name_ar ||
              'Vendor shop',

            averageRating,
            reviewCount,
          };
        }
      )
      .filter(
        (item) =>
          item.reviewCount > 0
      )
      .sort((a, b) => {
        if (
          b.averageRating !==
          a.averageRating
        ) {
          return (
            b.averageRating -
            a.averageRating
          );
        }

        return (
          b.reviewCount -
          a.reviewCount
        );
      })
      .slice(0, limit);

  return {
    topByProductsSold,
    topByRating,
  };
}


function buildLandmarkReviewAnalytics({
  reviews = [],
  landmarks = [],
  limit = 6,
}) {
  const landmarkNames = new Map(
    landmarks.map((landmark) => [
      landmark.id,
      landmark.title_en ||
        landmark.slug ||
        'Landmark',
    ])
  );

  const validReviews = [];

  for (const review of reviews) {
    const landmarkId =
      review.landmark_id;

    const rating =
      Number(review.rating);

    if (
      !landmarkId ||
      !Number.isFinite(rating) ||
      rating < 1 ||
      rating > 5
    ) {
      continue;
    }

    validReviews.push({
      landmarkId,
      rating,
    });
  }

  const totalReviews =
    validReviews.length;

  const totalRating =
    validReviews.reduce(
      (sum, review) =>
        sum + review.rating,
      0
    );

  const averageRating =
    totalReviews > 0
      ? Number(
          (
            totalRating /
            totalReviews
          ).toFixed(2)
        )
      : 0;

  let positiveReviews = 0;
  let neutralReviews = 0;
  let negativeReviews = 0;

  for (const review of validReviews) {
    if (review.rating >= 4) {
      positiveReviews += 1;
    } else if (review.rating === 3) {
      neutralReviews += 1;
    } else {
      negativeReviews += 1;
    }
  }

  const positivePercentage =
    totalReviews > 0
      ? Number(
          (
            (
              positiveReviews /
              totalReviews
            ) *
            100
          ).toFixed(1)
        )
      : 0;

  const reviewsByLandmark = {};

  for (const review of validReviews) {
    const landmarkId =
      review.landmarkId;

    if (!reviewsByLandmark[landmarkId]) {
      reviewsByLandmark[landmarkId] = {
        totalRating: 0,
        reviewCount: 0,
      };
    }

    reviewsByLandmark[
      landmarkId
    ].totalRating +=
      review.rating;

    reviewsByLandmark[
      landmarkId
    ].reviewCount += 1;
  }

  const topRatedLandmarks =
    Object.entries(
      reviewsByLandmark
    )
      .map(
        ([
          landmarkId,
          reviewData,
        ]) => {
          const reviewCount =
            reviewData.reviewCount;

          const landmarkAverage =
            reviewCount > 0
              ? Number(
                  (
                    reviewData
                      .totalRating /
                    reviewCount
                  ).toFixed(2)
                )
              : 0;

          return {
            landmarkId,

            label:
              landmarkNames.get(
                landmarkId
              ) ||
              landmarkId,

            averageRating:
              landmarkAverage,

            reviewCount,
          };
        }
      )
      .sort((a, b) => {
        if (
          b.averageRating !==
          a.averageRating
        ) {
          return (
            b.averageRating -
            a.averageRating
          );
        }

        return (
          b.reviewCount -
          a.reviewCount
        );
      })
      .slice(0, limit);

  return {
    overview: {
      totalReviews,
      averageRating,
      positiveReviews,
      neutralReviews,
      negativeReviews,
      positivePercentage,
    },

    topRatedLandmarks,
  };
}

async function getAdminAnalytics(
  supabaseAdmin,
  options = {}
) {
  const destinationSlug = String(
    typeof options === 'string'
      ? options
      : options?.destinationSlug || ''
  ).trim();

  const days = 7;
  const sevenDaysAgo = new Date(
    Date.now() - days * 24 * 60 * 60 * 1000
  ).toISOString();

  const emptyResult = () =>
    Promise.resolve({ data: [], error: null });

  let landmarksQuery = supabaseAdmin
    .from('landmarks')
    .select('id,slug,title_en');

  let vendorShopsQuery = supabaseAdmin
    .from('vendor_shops')
    .select('id,name_en,name_ar,status,is_active,commission_rate')
    .eq('status', 'approved')
    .eq('is_active', true);

  let routesQuery = supabaseAdmin
    .from('app_routes')
    .select('id');

  let profilesQuery = supabaseAdmin
    .from('profiles')
    .select('id,role,created_at,destination_slug');

  if (destinationSlug) {
    landmarksQuery = landmarksQuery.eq(
      'destination_slug',
      destinationSlug,
    );

    vendorShopsQuery = vendorShopsQuery.eq(
      'destination_slug',
      destinationSlug,
    );

    routesQuery = routesQuery.eq(
      'destination_slug',
      destinationSlug,
    );

    profilesQuery = profilesQuery.eq(
      'destination_slug',
      destinationSlug,
    );
  }

  const [
    landmarksRes,
    vendorShopsRes,
    routesRes,
    profilesRes,
  ] = await Promise.all([
    landmarksQuery,
    vendorShopsQuery,
    routesQuery,
    profilesQuery,
  ]);

  for (const response of [
    landmarksRes,
    vendorShopsRes,
    routesRes,
    profilesRes,
  ]) {
    if (response.error) throw response.error;
  }

  const landmarks = landmarksRes.data || [];
  const vendorShops = vendorShopsRes.data || [];
  const destinationRoutes = routesRes.data || [];
  const profiles = profilesRes.data || [];

  const profileIds = profiles
    .map((item) => item.id)
    .filter(Boolean);

  const approvedGuidesRes = profileIds.length > 0
    ? await supabaseAdmin
        .from('guide_profiles')
        .select('profile_id')
        .in('profile_id', profileIds)
        .eq('is_approved', true)
        .eq('application_status', 'approved')
    : { data: [], error: null };

  if (approvedGuidesRes.error) {
    throw approvedGuidesRes.error;
  }

  const approvedGuides = approvedGuidesRes.data || [];

  const landmarkIds = landmarks.map((item) => item.id).filter(Boolean);
  const shopIds = vendorShops.map((item) => item.id).filter(Boolean);
  const routeIds = destinationRoutes.map((item) => item.id).filter(Boolean);

  let planLogsQuery = supabaseAdmin
    .from('plan_generation_log')
    .select('id,generated_at,selected_route_id')
    .gte('generated_at', sevenDaysAgo)
    .order('generated_at', { ascending: true });

  if (destinationSlug) {
    planLogsQuery = routeIds.length > 0
      ? planLogsQuery.in('selected_route_id', routeIds)
      : emptyResult();
  }

  let tripPlansQuery = supabaseAdmin
    .from('trip_plans')
    .select('id,created_at,profile_id,destination_slug');

  if (destinationSlug) {
    tripPlansQuery = tripPlansQuery.eq(
      'destination_slug',
      destinationSlug,
    );
  }

  const reviewsQuery = destinationSlug
    ? (
        landmarkIds.length > 0
          ? supabaseAdmin
              .from('reviews')
              .select('rating,landmark_id,created_at')
              .in('landmark_id', landmarkIds)
          : emptyResult()
      )
    : supabaseAdmin
        .from('reviews')
        .select('rating,landmark_id,created_at');

  const createdOrdersQuery = destinationSlug
    ? (
        shopIds.length > 0
          ? supabaseAdmin
              .from('vendor_orders')
              .select('id,shop_id,status,created_at,currency')
              .in('shop_id', shopIds)
              .gte('created_at', sevenDaysAgo)
              .order('created_at', { ascending: true })
          : emptyResult()
      )
    : supabaseAdmin
        .from('vendor_orders')
        .select('id,shop_id,status,created_at,currency')
        .gte('created_at', sevenDaysAgo)
        .order('created_at', { ascending: true });

  const paidOrdersQuery = destinationSlug
    ? (
        shopIds.length > 0
          ? supabaseAdmin
              .from('vendor_orders')
              .select('id,shop_id,total,currency,paid_at')
              .in('shop_id', shopIds)
              .eq('payment_status', 'paid')
              .gte('paid_at', sevenDaysAgo)
              .order('paid_at', { ascending: true })
          : emptyResult()
      )
    : supabaseAdmin
        .from('vendor_orders')
        .select('id,shop_id,total,currency,paid_at')
        .eq('payment_status', 'paid')
        .gte('paid_at', sevenDaysAgo)
        .order('paid_at', { ascending: true });

  const refundedOrdersQuery = destinationSlug
    ? (
        shopIds.length > 0
          ? supabaseAdmin
              .from('vendor_orders')
              .select('id,shop_id,total,currency,refunded_at')
              .in('shop_id', shopIds)
              .eq('refund_status', 'refunded')
              .gte('refunded_at', sevenDaysAgo)
              .order('refunded_at', { ascending: true })
          : emptyResult()
      )
    : supabaseAdmin
        .from('vendor_orders')
        .select('id,shop_id,total,currency,refunded_at')
        .eq('refund_status', 'refunded')
        .gte('refunded_at', sevenDaysAgo)
        .order('refunded_at', { ascending: true });

  const eligibleVendorOrdersQuery = destinationSlug
    ? (
        shopIds.length > 0
          ? supabaseAdmin
              .from('vendor_orders')
              .select('id,shop_id')
              .in('shop_id', shopIds)
              .eq('status', 'completed')
              .eq('payment_status', 'paid')
              .neq('refund_status', 'refunded')
          : emptyResult()
      )
    : supabaseAdmin
        .from('vendor_orders')
        .select('id,shop_id')
        .eq('status', 'completed')
        .eq('payment_status', 'paid')
        .neq('refund_status', 'refunded');

  const vendorShopReviewsQuery = destinationSlug
    ? (
        shopIds.length > 0
          ? supabaseAdmin
              .from('vendor_shop_reviews')
              .select('shop_id,rating')
              .in('shop_id', shopIds)
          : emptyResult()
      )
    : supabaseAdmin
        .from('vendor_shop_reviews')
        .select('shop_id,rating');

  const commissionShopsQuery = destinationSlug
    ? Promise.resolve({
        data: vendorShops.filter(
          (shop) => Number(shop.commission_rate) > 0,
        ),
        error: null,
      })
    : supabaseAdmin
        .from('vendor_shops')
        .select('id,commission_rate')
        .gt('commission_rate', 0);

  const commissionOrdersQuery = destinationSlug
    ? (
        shopIds.length > 0
          ? supabaseAdmin
              .from('vendor_orders')
              .select(
                'shop_id,total,currency,payment_status,refund_status',
              )
              .in('shop_id', shopIds)
              .or(
                'payment_status.eq.paid,refund_status.eq.refunded',
              )
          : emptyResult()
      )
    : supabaseAdmin
        .from('vendor_orders')
        .select(
          'shop_id,total,currency,payment_status,refund_status',
        )
        .or(
          'payment_status.eq.paid,refund_status.eq.refunded',
        );

  const [
    tripPlansRes,
    planLogsRes,
    reviewsRes,
    createdOrdersRes,
    paidOrdersRes,
    refundedOrdersRes,
    eligibleVendorOrdersRes,
    vendorShopReviewsRes,
    commissionShopsRes,
    commissionOrdersRes,
  ] = await Promise.all([
    tripPlansQuery,
    planLogsQuery,
    reviewsQuery,
    createdOrdersQuery,
    paidOrdersQuery,
    refundedOrdersQuery,
    eligibleVendorOrdersQuery,
    vendorShopReviewsQuery,
    commissionShopsQuery,
    commissionOrdersQuery,
  ]);

  const responses = [
    tripPlansRes,
    planLogsRes,
    reviewsRes,
    createdOrdersRes,
    paidOrdersRes,
    refundedOrdersRes,
    eligibleVendorOrdersRes,
    vendorShopReviewsRes,
    commissionShopsRes,
    commissionOrdersRes,
  ];

  for (const response of responses) {
    if (response.error) throw response.error;
  }

  const tripPlans = tripPlansRes.data || [];
  const planLogs = planLogsRes.data || [];
  const reviews = reviewsRes.data || [];
  const createdOrders = createdOrdersRes.data || [];
  const paidOrders = paidOrdersRes.data || [];
  const refundedOrders = refundedOrdersRes.data || [];
  const eligibleVendorOrders = eligibleVendorOrdersRes.data || [];
  const vendorShopReviews = vendorShopReviewsRes.data || [];
  const commissionShops = commissionShopsRes.data || [];
  const commissionOrders = commissionOrdersRes.data || [];

  const eligibleOrderIds = eligibleVendorOrders
    .map((order) => order.id)
    .filter(Boolean);

  const vendorOrderItemsRes = eligibleOrderIds.length > 0
    ? await supabaseAdmin
        .from('vendor_order_items')
        .select('order_id,quantity')
        .in('order_id', eligibleOrderIds)
    : { data: [], error: null };

  if (vendorOrderItemsRes.error) {
    throw vendorOrderItemsRes.error;
  }

  const vendorOrderItems = vendorOrderItemsRes.data || [];

  const adminCommissionTotal = calculateAdminCommission({
    shops: commissionShops,
    orders: commissionOrders,
  });

  const topVendors = buildTopVendors({
    shops: vendorShops,
    eligibleOrders: eligibleVendorOrders,
    orderItems: vendorOrderItems,
    shopReviews: vendorShopReviews,
    limit: 6,
  });

  let quizAnalytics = {
    overview: {
      questionAttempts: 0,
      correctAttempts: 0,
      incorrectAttempts: 0,
      uniqueStudents: 0,
      correctAnswerRate: 0,
      averageScorePercentage: 0,
      completedQuizzes: 0,
    },
    activityDaily: [],
    performanceByLandmark: [],
    hardestQuizzes: [],
  };

  try {
    quizAnalytics = await getQuizAnalytics(
      supabaseAdmin,
      {
        days,
        limit: 6,
        destinationSlug,
      },
    );
  } catch (error) {
    console.error('Admin quiz analytics error:', error);
  }

  const landmarkReviewAnalytics = buildLandmarkReviewAnalytics({
    reviews,
    landmarks,
    limit: 6,
  });

  const landmarkTitle = {};
  for (const landmark of landmarks) {
    landmarkTitle[landmark.id] =
      landmark.title_en || landmark.slug;
  }

  const reviewLandmarkCounts = {};
  for (const review of reviews) {
    const id = review.landmark_id;
    if (!id) continue;
    reviewLandmarkCounts[id] =
      (reviewLandmarkCounts[id] || 0) + 1;
  }

  const topLandmarks = Object.entries(reviewLandmarkCounts)
    .map(([landmarkId, count]) => ({
      landmarkId,
      label: landmarkTitle[landmarkId] || landmarkId,
      count,
    }))
    .sort((a, b) => b.count - a.count)
    .slice(0, 6);

  const ratingBuckets = { 1: 0, 2: 0, 3: 0, 4: 0, 5: 0 };
  for (const review of reviews) {
    const rating = Math.round(Number(review.rating) || 0);
    if (rating >= 1 && rating <= 5) {
      ratingBuckets[rating] += 1;
    }
  }

  const totalReceived7d = money(
    paidOrders.reduce(
      (total, order) => total + money(order.total),
      0,
    ),
  );

  const totalRefunded7d = money(
    refundedOrders.reduce(
      (total, order) => total + money(order.total),
      0,
    ),
  );

  const netRevenue7d = money(
    totalReceived7d - totalRefunded7d,
  );

  const currency =
    paidOrders[0]?.currency ||
    refundedOrders[0]?.currency ||
    createdOrders[0]?.currency ||
    'ILS';

  return {
    summary: {
      totalUsers: profiles.length,
      totalSavedPlans: tripPlans.length,
      totalReviews: reviews.length,
      approvedVendors: vendorShops.length,
      approvedGuides: approvedGuides.length,
      orders7d: createdOrders.length,
      totalReceived7d,
      totalRefunded7d,
      netRevenue7d,
      adminCommissionTotal,
      currency,
    },

    usersByRole: countRoles(profiles),
    plansGeneratedDaily: groupByDay(
      planLogs,
      'generated_at',
      days,
    ),
    savedPlansDaily: groupByDay(
      tripPlans,
      'created_at',
      days,
    ),
    reviewsByRating: Object.entries(ratingBuckets).map(
      ([rating, count]) => ({
        rating: Number(rating),
        count,
      }),
    ),
    topLandmarksByReviews: topLandmarks,
    landmarkReviewOverview: landmarkReviewAnalytics.overview,
    topRatedLandmarks: landmarkReviewAnalytics.topRatedLandmarks,
    ordersRevenueDaily: groupOrdersRevenueByDay({
      createdOrders,
      paidOrders,
      refundedOrders,
      days,
    }),
    ordersByStatus: countOrderStatuses(createdOrders),
    topVendorsByProductsSold: topVendors.topByProductsSold,
    topVendorsByRating: topVendors.topByRating,
    quizPerformanceOverview: quizAnalytics.overview,
    quizActivityDaily: quizAnalytics.activityDaily,
    quizPerformanceByLandmark:
      quizAnalytics.performanceByLandmark,
    hardestQuizzes: quizAnalytics.hardestQuizzes,
  };
}

module.exports = {
  getAdminAnalytics,
};