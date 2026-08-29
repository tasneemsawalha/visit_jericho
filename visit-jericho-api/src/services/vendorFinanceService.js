function money(value) {
  const number = Number(value);

  if (!Number.isFinite(number)) {
    return 0;
  }

  return Math.round(number * 100) / 100;
}

function normalizeCommissionRate(value) {
  const rate = Number(value);

  if (!Number.isFinite(rate)) {
    return 0;
  }

  return Math.min(
    Math.max(rate, 0),
    1,
  );
}

function startOfUtcDay(date = new Date()) {
  return new Date(
    Date.UTC(
      date.getUTCFullYear(),
      date.getUTCMonth(),
      date.getUTCDate(),
    ),
  );
}

function addUtcDays(date, days) {
  const result = new Date(date);

  result.setUTCDate(
    result.getUTCDate() + days,
  );

  return result;
}

function dateKey(value) {
  if (!value) {
    return null;
  }

  const date = new Date(value);

  if (
    Number.isNaN(
      date.getTime(),
    )
  ) {
    return null;
  }

  return date
    .toISOString()
    .slice(0, 10);
}

function buildLastSevenDays() {
  const today =
    startOfUtcDay();

  const firstDay =
    addUtcDays(
      today,
      -6,
    );

  const rows = [];

  for (
    let index = 0;
    index < 7;
    index += 1
  ) {
    const currentDate =
      addUtcDays(
        firstDay,
        index,
      );

    rows.push({
      date: dateKey(
        currentDate,
      ),
    });
  }

  return {
    today,
    firstDay,
    rows,
  };
}

function initialOrderStatuses() {
  return {
    pending: 0,
    accepted: 0,
    preparing: 0,
    ready: 0,
    out_for_delivery: 0,
    completed: 0,
    rejected: 0,
    cancelled: 0,
  };
}

/*
 * يحسب ملخص أموال محل واحد
 * ويجهز بيانات رسومات آخر 7 أيام.
 */
async function getVendorFinanceSummary(
  supabaseAdmin,
  shopId,
) {
  if (!shopId) {
    return {
      error:
        'Shop id is required',
    };
  }

  /*
   * جلب نسبة العمولة الخاصة بالمحل.
   */
  const {
    data: shop,
    error: shopError,
  } = await supabaseAdmin
    .from('vendor_shops')
    .select(
      'id, commission_rate',
    )
    .eq(
      'id',
      shopId,
    )
    .maybeSingle();

  if (shopError) {
    throw shopError;
  }

  if (!shop) {
    return {
      error:
        'Shop not found',
    };
  }

  const commissionRate =
    normalizeCommissionRate(
      shop.commission_rate,
    );

  const {
    today,
    firstDay,
    rows: dateRows,
  } = buildLastSevenDays();

  const firstDayIso =
    firstDay.toISOString();

  /*
   * الاستعلام الأول:
   * كل الطلبات المدفوعة أو المسترجعة
   * لحساب الأرصدة المالية الكلية.
   *
   * الاستعلام الثاني:
   * طلبات آخر 7 أيام فقط
   * لحساب عدد الطلبات وحالاتها.
   */
  const [
    financeOrdersResponse,
    recentOrdersResponse,
  ] = await Promise.all([
    supabaseAdmin
      .from('vendor_orders')
      .select(
        [
          'id',
          'order_number',
          'status',
          'payment_method',
          'payment_status',
          'refund_status',
          'total',
          'currency',
          'paid_at',
          'refunded_at',
          'created_at',
        ].join(','),
      )
      .eq(
        'shop_id',
        shopId,
      )
      .or(
        'payment_status.eq.paid,refund_status.eq.refunded',
      )
      .order(
        'created_at',
        {
          ascending: false,
        },
      ),

    supabaseAdmin
      .from('vendor_orders')
      .select(
        [
          'id',
          'status',
          'created_at',
        ].join(','),
      )
      .eq(
        'shop_id',
        shopId,
      )
      .gte(
        'created_at',
        firstDayIso,
      )
      .order(
        'created_at',
        {
          ascending: true,
        },
      ),
  ]);

  if (
    financeOrdersResponse.error
  ) {
    throw financeOrdersResponse.error;
  }

  if (
    recentOrdersResponse.error
  ) {
    throw recentOrdersResponse.error;
  }

  const financeOrders =
    financeOrdersResponse.data || [];

  const recentOrders =
    recentOrdersResponse.data || [];

  /*
   * =========================
   * الملخص المالي الكلي
   * =========================
   */
  let totalReceived = 0;
  let totalRefunded = 0;
  let paidOrdersCount = 0;
  let refundedOrdersCount = 0;

  for (
    const order of financeOrders
  ) {
    const amount =
      money(order.total);

    if (
      order.payment_status ===
      'paid'
    ) {
      totalReceived += amount;
      paidOrdersCount += 1;
    }

    if (
      order.refund_status ===
      'refunded'
    ) {
      totalRefunded += amount;
      refundedOrdersCount += 1;
    }
  }

  totalReceived =
    money(totalReceived);

  totalRefunded =
    money(totalRefunded);

  const grossBalance =
    money(
      totalReceived -
        totalRefunded,
    );

  const commissionableBalance =
    Math.max(
      grossBalance,
      0,
    );

  const adminCommission =
    money(
      commissionableBalance *
        commissionRate,
    );

  const netBalance =
    money(
      grossBalance -
        adminCommission,
    );

  /*
   * =========================
   * Orders created — 7 days
   * =========================
   */
  const ordersDaily =
    dateRows.map(
      (row) => ({
        date: row.date,
        orders: 0,
      }),
    );

  const ordersDailyByDate =
    new Map(
      ordersDaily.map(
        (row) => [
          row.date,
          row,
        ],
      ),
    );

  /*
   * =========================
   * Orders by status — 7 days
   * =========================
   */
  const ordersByStatus =
    initialOrderStatuses();

  for (
    const order of recentOrders
  ) {
    const createdDate =
      dateKey(
        order.created_at,
      );

    const dailyRow =
      ordersDailyByDate.get(
        createdDate,
      );

    if (dailyRow) {
      dailyRow.orders += 1;
    }

    const status =
      String(
        order.status || '',
      )
        .trim()
        .toLowerCase();

    if (
      Object.prototype.hasOwnProperty.call(
        ordersByStatus,
        status,
      )
    ) {
      ordersByStatus[status] += 1;
    }
  }

  const totalOrders7d =
    recentOrders.length;

  /*
   * =========================
   * Sales & net earnings
   * آخر 7 أيام
   * =========================
   */
  const earningsDaily =
    dateRows.map(
      (row) => ({
        date: row.date,

        received: 0,
        refunded: 0,

        grossSales: 0,

        adminCommission: 0,

        netEarnings: 0,
        netMovement: 0,
      }),
    );

  const earningsByDate =
    new Map(
      earningsDaily.map(
        (row) => [
          row.date,
          row,
        ],
      ),
    );

  for (
    const order of financeOrders
  ) {
    const amount =
      money(order.total);

    if (
      order.payment_status ===
      'paid'
    ) {
      const paidDate =
        dateKey(
          order.paid_at ||
            order.created_at,
        );

      const paidRow =
        earningsByDate.get(
          paidDate,
        );

      if (paidRow) {
        paidRow.received +=
          amount;
      }
    }

    if (
      order.refund_status ===
      'refunded'
    ) {
      const refundedDate =
        dateKey(
          order.refunded_at ||
            order.created_at,
        );

      const refundedRow =
        earningsByDate.get(
          refundedDate,
        );

      if (refundedRow) {
        refundedRow.refunded +=
          amount;
      }
    }
  }

  for (
  const row of earningsDaily
) {
  row.received =
    money(
      row.received,
    );

  row.refunded =
    money(
      row.refunded,
    );

  /*
   * صافي المبيعات أو الحركة قبل العمولة.
   *
   * قد يكون موجبًا:
   * توجد مبيعات أكثر من المسترجعات.
   *
   * وقد يكون سالبًا:
   * توجد مسترجعات أكثر من مبيعات اليوم.
   */
  row.grossSales =
    money(
      row.received -
        row.refunded,
    );

  /*
   * تعديل العمولة لذلك اليوم.
   *
   * عند المبيعات تكون العمولة موجبة.
   * عند المسترجعات تكون سالبة،
   * أي يتم إرجاع حصة العمولة.
   */
  row.adminCommission =
    money(
      row.grossSales *
        commissionRate,
    );

  /*
   * صافي حركة الفندور بعد العمولة.
   */
  row.netMovement =
    money(
      row.grossSales -
        row.adminCommission,
    );

  /*
   * نبقي الحقل القديم للتوافق
   * مع أي صفحة تستخدمه.
   */
  row.netEarnings =
    row.netMovement;
}

  return {
    summary: {
      currency:
        financeOrders[0]
          ?.currency ||
        'ILS',

      totalReceived,
      totalRefunded,

      grossBalance,

      commissionRate,

      commissionPercent:
        money(
          commissionRate *
            100,
        ),

      adminCommission,

      netBalance,

      paidOrdersCount,
      refundedOrdersCount,
    },

    analytics: {
      period: {
        days: 7,

        from:
          dateKey(
            firstDay,
          ),

        to:
          dateKey(
            today,
          ),
      },

      /*
       * بيانات Bar Chart.
       */
      ordersDaily,

      /*
       * بيانات Donut Chart.
       */
      ordersByStatus,

      totalOrders7d,

      /*
       * بيانات Line Chart.
       */
      earningsDaily,
    },
  };
}

module.exports = {
  getVendorFinanceSummary,
};