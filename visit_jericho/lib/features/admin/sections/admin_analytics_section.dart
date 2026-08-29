import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../data/admin_service.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';

class AdminAnalyticsSection extends StatefulWidget {
  final String token;
  final String destinationSlug;

  const AdminAnalyticsSection({super.key, required this.token, required this.destinationSlug});

  @override
  State<AdminAnalyticsSection> createState() => _AdminAnalyticsSectionState();
}

class _AdminAnalyticsSectionState extends State<AdminAnalyticsSection> {
  final _admin = AdminService();
  Map<String, dynamic>? _analytics;
  String? _error;
  bool _loading = true;
  bool _topVendorsByRating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminAnalyticsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destinationSlug != widget.destinationSlug) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final resp = await _admin.getAnalytics(widget.token, destinationSlug: widget.destinationSlug);
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      final data = Map<String, dynamic>.from(resp.data as Map);
      setState(() {
        _analytics = data['analytics'] is Map
            ? Map<String, dynamic>.from(data['analytics'] as Map)
            : null;
        _loading = false;
      });
    } else {
      setState(() {
        _error = (resp.data is Map ? resp.data['error'] : null)?.toString() ??
            'Could not load analytics';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width > 900;

    return AdminScaffoldBody(
      title: 'Analytics',
      subtitle:
    'Usage trends from orders, revenue, vendors, plans, landmarks, users, and reviews.',
      action: IconButton(
        onPressed: _load,
        style: IconButton.styleFrom(
          backgroundColor: AdminTheme.accentLight,
          foregroundColor: AdminTheme.textSecondary,
        ),
        icon: const Icon(Icons.refresh_rounded, size: 20),
      ),
      child: _loading
          ? const Center(child: CircularProgressIndicator(color: AdminTheme.accent))
          : _error != null
              ? Center(child: AdminErrorBanner(message: _error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  color: AdminTheme.accent,
                  child: ListView(
                    children: [
                      _summaryRow(),
const SizedBox(height: 16),

// أول صف: الخطط والمستخدمون
if (wide)
  Row(
    crossAxisAlignment:
        CrossAxisAlignment.start,
    children: [
      Expanded(
        child: _plansChart(),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: _usersChart(),
      ),
    ],
  )
else ...[
  _plansChart(),
  const SizedBox(height: 14),
  _usersChart(),
],

const SizedBox(height: 14),

// ثاني صف: تقييمات المعالم وأفضل المعالم
if (wide)
  Row(
    crossAxisAlignment:
        CrossAxisAlignment.start,
    children: [
      Expanded(
        child: _ratingsChart(),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: _topLandmarksChart(),
      ),
    ],
  )
else ...[
  _ratingsChart(),
  const SizedBox(height: 14),
  _topLandmarksChart(),
],

const SizedBox(height: 14),


// أفضل البائعين
_topVendorsChart(),

const SizedBox(height: 14),

// الاختبارات
if (wide)
  Row(
    crossAxisAlignment:
        CrossAxisAlignment.start,
    children: [
      Expanded(
        child: _quizOverviewChart(),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: _quizActivityChart(),
      ),
    ],
  )
else ...[
  _quizOverviewChart(),
  const SizedBox(height: 14),
  _quizActivityChart(),
],

const SizedBox(height: 20),
                    ],
                  ),
                ),
    );
  }

  Widget _summaryRow() {
    final summary = _analytics?['summary'] is Map
        ? Map<String, dynamic>.from(_analytics!['summary'] as Map)
        : <String, dynamic>{};

        final adminCommission =
    double.tryParse(
      summary['adminCommissionTotal']
              ?.toString() ??
          '',
    ) ??
    0;

final currency =
    (summary['currency'] ?? 'ILS')
        .toString();

    final items = <Map<String, Object>>[
  {
    'label': 'Users',
    'value': summary['totalUsers'] ?? 0,
  },
  {
    'label': 'Saved plans',
    'value': summary['totalSavedPlans'] ?? 0,
  },
  {
    'label': 'Reviews',
    'value': summary['totalReviews'] ?? 0,
  },
 {
  'label': 'Approved vendors',
  'value':
      summary['approvedVendors'] ?? 0,
},


{
  'label': 'Approved guides',
  'value':
      summary['approvedGuides'] ?? 0,
},
  {
    'label': 'Admin commission',
    'value':
        '${adminCommission.toStringAsFixed(2)} $currency',
  },
];

    return Column(
  children: items.map(
    (item) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SizedBox(
          width: double.infinity,
          child: AdminTheme.glassPanel(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            child: Column(
  crossAxisAlignment: CrossAxisAlignment.center,
  children: [
    Text(
      '${item['value']}',
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: AdminTheme.textPrimary,
        fontSize: 22,
        fontWeight: FontWeight.w900,
      ),
    ),
    const SizedBox(height: 3),
    Text(
      '${item['label']}',
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: AdminTheme.textMuted,
        fontSize: 12,
      ),
    ),
  ],
),
          ),
        ),
      );
    },
  ).toList(),
);
  }

  Widget _chartCard({required String title, required Widget child, double height = 260}) {
    return AdminTheme.glassPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AdminTheme.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(height: height, child: child),
        ],
      ),
    );
  }


  Widget _legendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: AdminTheme.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
List<Map<String, dynamic>> _ordersRevenueRows() {
    return (_analytics?['ordersRevenueDaily'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (item) => Map<String, dynamic>.from(item),
        )
        .toList();
  }

  double _analyticsNumber(
    Map<String, dynamic> row,
    String key,
  ) {
    final value = row[key];

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  String _analyticsCurrency() {
    final summary = _analytics?['summary'] is Map
        ? Map<String, dynamic>.from(
            _analytics!['summary'] as Map,
          )
        : <String, dynamic>{};

    return (summary['currency'] ?? 'ILS').toString();
  }

  Widget _ordersCreatedChart() {
    final rows = _ordersRevenueRows();

    final labels = rows
        .map(
          (row) => _shortDate(
            row['date']?.toString(),
          ),
        )
        .toList();

    final values = rows
        .map(
          (row) => _analyticsNumber(
            row,
            'orders',
          ),
        )
        .toList();

    final maxY = values.fold<double>(
      0,
      (current, value) => current > value ? current : value,
    );

    final hasData = values.any(
      (value) => value > 0,
    );

    return _chartCard(
      title: 'Orders created (7 days)',
      height: 320,
      child: !hasData
          ? const Center(
              child: Text(
                'No orders were created during the last 7 days.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AdminTheme.textMuted,
                  fontSize: 12,
                ),
              ),
            )
          : BarChart(
              BarChartData(
                maxY: maxY < 1 ? 4 : maxY + 1,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(
                  show: false,
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: AdminTheme.border.withValues(
                      alpha: 0.75,
                    ),
                    strokeWidth: 1,
                  ),
                ),
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    tooltipPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    tooltipMargin: 8,
                    getTooltipItem: (
                      group,
                      groupIndex,
                      rod,
                      rodIndex,
                    ) {
                      final index = group.x.toInt();

                      if (index < 0 || index >= labels.length) {
                        return null;
                      }

                      return BarTooltipItem(
                        '${labels[index]}\n',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                        children: [
                          TextSpan(
                            text: 'Orders: ${rod.toY.toInt()}',
                            style: const TextStyle(
                              color: Color(0xFFDCEBFF),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: false,
                    ),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: false,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      getTitlesWidget: (value, _) {
                        return Text(
                          value.toInt().toString(),
                          style: const TextStyle(
                            color: AdminTheme.textMuted,
                            fontSize: 10,
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: 30,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();

                        if (index < 0 || index >= labels.length) {
                          return const SizedBox.shrink();
                        }

                        return SideTitleWidget(
                          axisSide: meta.axisSide,
                          space: 7,
                          child: Text(
                            labels[index],
                            style: const TextStyle(
                              color: AdminTheme.textMuted,
                              fontSize: 9,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(
                  values.length,
                  (index) => BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: values[index],
                        width: 22,
                        gradient: const LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Color(0xFF2563EB),
                            Color(0xFF3B82F6),
                            Color(0xFF60A5FA),
                          ],
                        ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(7),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              swapAnimationDuration: const Duration(
                milliseconds: 850,
              ),
              swapAnimationCurve: Curves.easeOutCubic,
            ),
    );
  }

  Widget _paymentsRevenueChart() {
    final rows = _ordersRevenueRows();
    final currency = _analyticsCurrency();

    final labels = rows
        .map(
          (row) => _shortDate(
            row['date']?.toString(),
          ),
        )
        .toList();

    final received = rows
        .map(
          (row) => _analyticsNumber(
            row,
            'received',
          ),
        )
        .toList();

    final refunded = rows
        .map(
          (row) => _analyticsNumber(
            row,
            'refunded',
          ),
        )
        .toList();

    final netRevenue = rows
        .map(
          (row) => _analyticsNumber(
            row,
            'net',
          ),
        )
        .toList();

    final hasData = received.any(
          (value) => value != 0,
        ) ||
        refunded.any(
          (value) => value != 0,
        ) ||
        netRevenue.any(
          (value) => value != 0,
        );

    final values = <double>[
      0,
      ...received,
      ...refunded,
      ...netRevenue,
    ];

    final rawMaxY = values.fold<double>(
      0,
      (current, value) => current > value ? current : value,
    );

    final rawMinY = values.fold<double>(
      0,
      (current, value) => current < value ? current : value,
    );

    final range = (rawMaxY - rawMinY).abs();
    final padding = range < 1 ? 10.0 : range * 0.15;

    final minY = rawMinY < 0 ? rawMinY - padding : 0.0;
    final maxY = rawMaxY > 0 ? rawMaxY + padding : 10.0;

    const receivedColor = Color(0xFF22C55E);
    const refundedColor = Color(0xFFF59E0B);
    const netColor = Color(0xFF7C3AED);

    return _chartCard(
      title: 'Payments & net revenue ($currency) — 7 days',
      height: 350,
      child: !hasData
          ? const Center(
              child: Text(
                'No payments or refunds were recorded during the last 7 days.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AdminTheme.textMuted,
                  fontSize: 12,
                ),
              ),
            )
          : Column(
              children: [
                Wrap(
                  spacing: 18,
                  runSpacing: 8,
                  children: [
                    _legendItem(
                      'Received',
                      receivedColor,
                    ),
                    _legendItem(
                      'Refunded',
                      refundedColor,
                    ),
                    _legendItem(
                      'Net revenue',
                      netColor,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: LineChart(
                    LineChartData(
                      minX: 0,
                      maxX: (labels.length - 1).toDouble(),
                      minY: minY,
                      maxY: maxY,
                      borderData: FlBorderData(
                        show: false,
                      ),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: AdminTheme.border.withValues(
                            alpha: 0.75,
                          ),
                          strokeWidth: 1,
                        ),
                      ),
                      lineTouchData: LineTouchData(
                        enabled: true,
                        touchTooltipData: LineTouchTooltipData(
                          fitInsideHorizontally: true,
                          fitInsideVertically: true,
                          tooltipPadding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 9,
                          ),
                          getTooltipItems: (spots) {
                            const names = [
                              'Received',
                              'Refunded',
                              'Net revenue',
                            ];

                            return spots.map(
                              (spot) {
                                final index = spot.x.toInt();

                                final date = index >= 0 &&
                                        index < labels.length
                                    ? labels[index]
                                    : '';

                                return LineTooltipItem(
                                  '${names[spot.barIndex]}: '
                                  '${spot.y.toStringAsFixed(2)} '
                                  '$currency\n'
                                  '$date',
                                  const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                );
                              },
                            ).toList();
                          },
                        ),
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: false,
                          ),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: false,
                          ),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 44,
                            getTitlesWidget: (value, _) {
                              return Text(
                                NumberFormat.compact().format(value),
                                style: const TextStyle(
                                  color: AdminTheme.textMuted,
                                  fontSize: 9,
                                ),
                              );
                            },
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 1,
                            reservedSize: 30,
                            getTitlesWidget: (value, meta) {
                              final index = value.toInt();

                              if (index < 0 || index >= labels.length) {
                                return const SizedBox.shrink();
                              }

                              return SideTitleWidget(
                                axisSide: meta.axisSide,
                                space: 7,
                                child: Text(
                                  labels[index],
                                  style: const TextStyle(
                                    color: AdminTheme.textMuted,
                                    fontSize: 9,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: List.generate(
                            received.length,
                            (index) => FlSpot(
                              index.toDouble(),
                              received[index],
                            ),
                          ),
                          isCurved: true,
                          color: receivedColor,
                          barWidth: 3,
                          dotData: const FlDotData(
                            show: true,
                          ),
                          belowBarData: BarAreaData(
                            show: true,
                            color: receivedColor.withValues(
                              alpha: 0.08,
                            ),
                          ),
                        ),
                        LineChartBarData(
                          spots: List.generate(
                            refunded.length,
                            (index) => FlSpot(
                              index.toDouble(),
                              refunded[index],
                            ),
                          ),
                          isCurved: true,
                          color: refundedColor,
                          barWidth: 3,
                          dotData: const FlDotData(
                            show: true,
                          ),
                          belowBarData: BarAreaData(
                            show: false,
                          ),
                        ),
                        LineChartBarData(
                          spots: List.generate(
                            netRevenue.length,
                            (index) => FlSpot(
                              index.toDouble(),
                              netRevenue[index],
                            ),
                          ),
                          isCurved: true,
                          color: netColor,
                          barWidth: 3,
                          dotData: const FlDotData(
                            show: true,
                          ),
                          belowBarData: BarAreaData(
                            show: true,
                            color: netColor.withValues(
                              alpha: 0.07,
                            ),
                          ),
                        ),
                      ],
                    ),
                    duration: const Duration(
                      milliseconds: 900,
                    ),
                    curve: Curves.easeOutCubic,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _ordersStatusChart() {
  final allRows =
      (_analytics?['ordersByStatus']
                  as List? ??
              const [])
          .whereType<Map>()
          .map(
            (item) =>
                Map<String, dynamic>.from(
              item,
            ),
          )
          .toList();

  final rows = allRows.where(
    (row) {
      final count = row['count'];

      if (count is num) {
        return count > 0;
      }

      return (int.tryParse(
                count?.toString() ?? '',
              ) ??
              0) >
          0;
    },
  ).toList();

  const colors = <String, Color>{
    'pending': Color(0xFFF59E0B),
    'accepted': Color(0xFF3B82F6),
    'preparing': Color(0xFF8B5CF6),
    'ready': Color(0xFF14B8A6),
    'out_for_delivery':
        Color(0xFF6366F1),
    'completed': Color(0xFF22C55E),
    'rejected': Color(0xFFEF4444),
    'cancelled': Color(0xFF94A3B8),
    'unknown': Color(0xFF64748B),
  };

  String statusLabel(
    String status,
  ) {
    switch (status) {
      case 'pending':
        return 'Pending';

      case 'accepted':
        return 'Accepted';

      case 'preparing':
        return 'Preparing';

      case 'ready':
        return 'Ready';

      case 'out_for_delivery':
        return 'Out for delivery';

      case 'completed':
        return 'Completed';

      case 'rejected':
        return 'Rejected';

      case 'cancelled':
      case 'canceled':
        return 'Cancelled';

      default:
        return status
            .replaceAll('_', ' ');
    }
  }

  int readCount(
    Map<String, dynamic> row,
  ) {
    final value = row['count'];

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  final total = rows.fold<int>(
    0,
    (sum, row) =>
        sum + readCount(row),
  );

  return _chartCard(
    title: 'Orders by status (7 days)',
    height: 320,
    child: rows.isEmpty
        ? const Center(
            child: Text(
              'No orders were created during the last 7 days.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color:
                    AdminTheme.textMuted,
                fontSize: 12,
              ),
            ),
          )
        : Column(
            children: [
              Expanded(
                child: Stack(
                  alignment:
                      Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        sectionsSpace: 3,
                        centerSpaceRadius: 57,
                        startDegreeOffset: -90,
                        pieTouchData:
                            PieTouchData(
                          enabled: true,
                        ),
                        sections:
                            List.generate(
                          rows.length,
                          (index) {
                            final status =
                                (rows[index]
                                            ['label'] ??
                                        'unknown')
                                    .toString();

                            final count =
                                readCount(
                              rows[index],
                            );

                            final color =
                                colors[status] ??
                                    const Color(
                                      0xFF64748B,
                                    );

                            return PieChartSectionData(
                              value:
                                  count.toDouble(),
                              color: color,
                              radius: 62,
                              title:
                                  count.toString(),
                              titleStyle:
                                  const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight:
                                    FontWeight.w900,
                              ),
                            );
                          },
                        ),
                      ),
                      swapAnimationDuration:
                          const Duration(
                        milliseconds: 900,
                      ),
                      swapAnimationCurve:
                          Curves.easeOutCubic,
                    ),

                    Column(
                      mainAxisSize:
                          MainAxisSize.min,
                      children: [
                        Text(
                          '$total',
                          style:
                              const TextStyle(
                            color: AdminTheme
                                .textPrimary,
                            fontSize: 25,
                            fontWeight:
                                FontWeight.w900,
                          ),
                        ),
                        const Text(
                          'Orders',
                          style: TextStyle(
                            color: AdminTheme
                                .textMuted,
                            fontSize: 10,
                            fontWeight:
                                FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              Wrap(
                alignment:
                    WrapAlignment.center,
                spacing: 14,
                runSpacing: 9,
                children:
                    List.generate(
                  rows.length,
                  (index) {
                    final status =
                        (rows[index]['label'] ??
                                'unknown')
                            .toString();

                    final count =
                        readCount(
                      rows[index],
                    );

                    return _legendItem(
                      '${statusLabel(status)} ($count)',
                      colors[status] ??
                          const Color(
                            0xFF64748B,
                          ),
                    );
                  },
                ),
              ),
            ],
          ),
  );
}

Widget _topVendorsChart() {
  final soldRows =
      (_analytics?['topVendorsByProductsSold']
                  as List? ??
              const [])
          .whereType<Map>()
          .map(
            (item) =>
                Map<String, dynamic>.from(
              item,
            ),
          )
          .toList();

  final ratingRows =
      (_analytics?['topVendorsByRating']
                  as List? ??
              const [])
          .whereType<Map>()
          .map(
            (item) =>
                Map<String, dynamic>.from(
              item,
            ),
          )
          .toList();

  final showRating =
      _topVendorsByRating;

  final rows =
      showRating
          ? ratingRows
          : soldRows;

  final valueKey =
      showRating
          ? 'averageRating'
          : 'productsSold';

  final values = rows
      .map(
        (row) => _analyticsNumber(
          row,
          valueKey,
        ),
      )
      .toList();

  final highestValue =
      values.fold<double>(
    0,
    (current, value) =>
        current > value
            ? current
            : value,
  );

  final maxY = showRating
      ? 5.0
      : highestValue < 1
          ? 4.0
          : highestValue + 1;

  final calculatedWidth =
      rows.length * 155.0;

  final chartWidth =
      calculatedWidth < 560
          ? 560.0
          : calculatedWidth;

  int readReviewCount(
    Map<String, dynamic> row,
  ) {
    final value =
        row['reviewCount'];

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  const productsColor =
      Color(0xFF7C3AED);

  const ratingColor =
      Color(0xFFF59E0B);

  final selectedColor =
      showRating
          ? ratingColor
          : productsColor;

  return _chartCard(
    title: 'Top vendors (all time)',
    height: 390,
    child: Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text(
                'Products sold',
              ),
              selected:
                  !showRating,
              onSelected: (selected) {
                if (!selected) {
                  return;
                }

                setState(() {
                  _topVendorsByRating =
                      false;
                });
              },
              selectedColor:
                  AdminTheme.accentLight,
              backgroundColor:
                  Colors.white.withValues(
                alpha: 0.7,
              ),
              side: BorderSide(
                color: !showRating
                    ? AdminTheme.accent
                    : AdminTheme.border,
              ),
              labelStyle: TextStyle(
                color: !showRating
                    ? AdminTheme.accent
                    : AdminTheme
                        .textSecondary,
                fontSize: 11,
                fontWeight:
                    FontWeight.w700,
              ),
            ),

            ChoiceChip(
              label: const Text(
                'Rating',
              ),
              selected:
                  showRating,
              onSelected: (selected) {
                if (!selected) {
                  return;
                }

                setState(() {
                  _topVendorsByRating =
                      true;
                });
              },
              selectedColor:
                  const Color(
                0xFFFFF3D6,
              ),
              backgroundColor:
                  Colors.white.withValues(
                alpha: 0.7,
              ),
              side: BorderSide(
                color: showRating
                    ? ratingColor
                    : AdminTheme.border,
              ),
              labelStyle: TextStyle(
                color: showRating
                    ? const Color(
                        0xFFB26A00,
                      )
                    : AdminTheme
                        .textSecondary,
                fontSize: 11,
                fontWeight:
                    FontWeight.w700,
              ),
            ),
          ],
        ),

        const SizedBox(height: 8),

        Text(
          showRating
              ? 'Average shop rating. Review count is shown in the tooltip.'
              : 'Total product quantities sold from completed, paid, and non-refunded orders.',
          style: const TextStyle(
            color:
                AdminTheme.textMuted,
            fontSize: 10,
            height: 1.35,
          ),
        ),

        const SizedBox(height: 14),

        Expanded(
          child: rows.isEmpty
              ? Center(
                  child: Text(
                    showRating
                        ? 'No approved vendor shop ratings are available yet.'
                        : 'No completed and paid vendor sales are available yet.',
                    textAlign:
                        TextAlign.center,
                    style:
                        const TextStyle(
                      color: AdminTheme
                          .textMuted,
                      fontSize: 12,
                    ),
                  ),
                )
             : Center(
    child: Scrollbar(
      thumbVisibility:
          rows.length > 4,
                  child:
                      SingleChildScrollView(
                    scrollDirection:
                        Axis.horizontal,
                    child: SizedBox(
                      width: chartWidth,
                      child: BarChart(
                        BarChartData(
                          minY: 0,
                          maxY: maxY,
                          alignment:
                              BarChartAlignment
                                  .spaceAround,

                          gridData:
                              FlGridData(
                            show: true,
                            drawVerticalLine:
                                false,
                            getDrawingHorizontalLine:
                                (_) => FlLine(
                              color: AdminTheme
                                  .border
                                  .withValues(
                                alpha: 0.8,
                              ),
                              strokeWidth: 1,
                            ),
                          ),

                          borderData:
                              FlBorderData(
                            show: false,
                          ),

                          barTouchData:
                              BarTouchData(
                            enabled: true,
                            touchTooltipData:
                                BarTouchTooltipData(
                              fitInsideHorizontally:
                                  true,
                              fitInsideVertically:
                                  true,
                              tooltipPadding:
                                  const EdgeInsets
                                      .symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              tooltipMargin: 8,
                              getTooltipItem: (
                                group,
                                groupIndex,
                                rod,
                                rodIndex,
                              ) {
                                final index =
                                    group.x
                                        .toInt();

                                if (index < 0 ||
                                    index >=
                                        rows
                                            .length) {
                                  return null;
                                }

                                final name =
                                    (rows[index]
                                                [
                                                'shopName'] ??
                                            'Vendor shop')
                                        .toString();

                                if (showRating) {
                                  final reviewCount =
                                      readReviewCount(
                                    rows[index],
                                  );

                                  return BarTooltipItem(
                                    '$name\n'
                                    '${rod.toY.toStringAsFixed(2)} / 5\n'
                                    '$reviewCount ${reviewCount == 1 ? 'review' : 'reviews'}',
                                    const TextStyle(
                                      color:
                                          Colors
                                              .white,
                                      fontSize:
                                          10,
                                      fontWeight:
                                          FontWeight
                                              .w700,
                                      height:
                                          1.35,
                                    ),
                                  );
                                }

                                return BarTooltipItem(
                                  '$name\n'
                                  '${rod.toY.toInt()} products sold',
                                  const TextStyle(
                                    color:
                                        Colors
                                            .white,
                                    fontSize: 10,
                                    fontWeight:
                                        FontWeight
                                            .w700,
                                    height: 1.35,
                                  ),
                                );
                              },
                            ),
                          ),

                          titlesData:
                              FlTitlesData(
                            topTitles:
                                const AxisTitles(
                              sideTitles:
                                  SideTitles(
                                showTitles:
                                    false,
                              ),
                            ),

                            rightTitles:
                                const AxisTitles(
                              sideTitles:
                                  SideTitles(
                                showTitles:
                                    false,
                              ),
                            ),

                            leftTitles:
                                AxisTitles(
                              sideTitles:
                                  SideTitles(
                                showTitles:
                                    true,
                                reservedSize:
                                    38,
                                getTitlesWidget:
                                    (
                                  value,
                                  _,
                                ) {
                                  return Text(
                                    showRating
                                        ? value
                                            .toStringAsFixed(
                                            value ==
                                                    value
                                                        .roundToDouble()
                                                ? 0
                                                : 1,
                                          )
                                        : value
                                            .toInt()
                                            .toString(),
                                    style:
                                        const TextStyle(
                                      color:
                                          AdminTheme
                                              .textMuted,
                                      fontSize:
                                          9,
                                    ),
                                  );
                                },
                              ),
                            ),

                            bottomTitles:
                                AxisTitles(
                              sideTitles:
                                  SideTitles(
                                showTitles:
                                    true,
                                interval: 1,
                                reservedSize:
                                    74,
                                getTitlesWidget:
                                    (
                                  value,
                                  meta,
                                ) {
                                  final index =
                                      value
                                          .toInt();

                                  if (index <
                                          0 ||
                                      index >=
                                          rows
                                              .length) {
                                    return const SizedBox
                                        .shrink();
                                  }

                                  final name =
                                      (rows[index]
                                                  [
                                                  'shopName'] ??
                                              'Vendor shop')
                                          .toString();

                                  return SideTitleWidget(
                                    axisSide: meta
                                        .axisSide,
                                    space: 9,
                                    child:
                                        SizedBox(
                                      width:
                                          125,
                                      child:
                                          Text(
                                        name,
                                        maxLines:
                                            3,
                                        overflow:
                                            TextOverflow
                                                .ellipsis,
                                        textAlign:
                                            TextAlign
                                                .center,
                                        style:
                                            const TextStyle(
                                          color:
                                              AdminTheme
                                                  .textMuted,
                                          fontSize:
                                              9,
                                          height:
                                              1.18,
                                          fontWeight:
                                              FontWeight
                                                  .w600,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),

                          barGroups:
                              List.generate(
                            rows.length,
                            (index) {
                              return BarChartGroupData(
                                x: index,
                                barRods: [
                                  BarChartRodData(
                                    toY:
                                        values[
                                            index],
                                    width: 28,
                                    gradient:
                                        LinearGradient(
                                      begin:
                                          Alignment
                                              .bottomCenter,
                                      end:
                                          Alignment
                                              .topCenter,
                                      colors:
                                          showRating
                                              ? const [
                                                  Color(
                                                    0xFFF59E0B,
                                                  ),
                                                  Color(
                                                    0xFFFBBF24,
                                                  ),
                                                  Color(
                                                    0xFFFCD34D,
                                                  ),
                                                ]
                                              : const [
                                                  Color(
                                                    0xFF6D3AEF,
                                                  ),
                                                  Color(
                                                    0xFF8B5CF6,
                                                  ),
                                                  Color(
                                                    0xFFA78BFA,
                                                  ),
                                                ],
                                    ),
                                    borderRadius:
                                        const BorderRadius
                                            .vertical(
                                      top:
                                          Radius.circular(
                                        8,
                                      ),
                                    ),
                                    backDrawRodData:
                                        BackgroundBarChartRodData(
                                      show: true,
                                      toY: maxY,
                                      color: selectedColor
                                          .withValues(
                                        alpha:
                                            0.08,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        swapAnimationDuration:
                            const Duration(
                          milliseconds:
                              900,
                        ),
                        swapAnimationCurve:
                            Curves
                                .easeOutCubic,
                      ),
                    ),
                  ),
                ),
                
        ),
        ),
      ],
    ),
  );
}


Widget _quizOverviewChart() {
  final overview =
      _analytics?['quizPerformanceOverview']
              is Map
          ? Map<String, dynamic>.from(
              _analytics![
                      'quizPerformanceOverview']
                  as Map,
            )
          : <String, dynamic>{};

  int readInt(String key) {
    final value = overview[key];

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  double readDouble(String key) {
    final value = overview[key];

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  final questionAttempts =
      readInt('questionAttempts');

  final correctAttempts =
      readInt('correctAttempts');

  final incorrectAttempts =
      readInt('incorrectAttempts');

  final uniqueStudents =
      readInt('uniqueStudents');

  final completedQuizzes =
      readInt('completedQuizzes');

  final correctAnswerRate =
      readDouble('correctAnswerRate');

  final averageScorePercentage =
      readDouble(
        'averageScorePercentage',
      );

  Widget metric({
    required String value,
    required String label,
  }) {
    return Container(
      width: 120,
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 11,
      ),
      decoration: BoxDecoration(
        color: AdminTheme.accentLight
            .withValues(
          alpha: 0.42,
        ),
        borderRadius:
            BorderRadius.circular(12),
        border: Border.all(
          color: AdminTheme.border,
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color:
                  AdminTheme.textPrimary,
              fontSize: 18,
              fontWeight:
                  FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color:
                  AdminTheme.textMuted,
              fontSize: 9,
              fontWeight:
                  FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  const correctColor =
      Color(0xFF22C55E);

  const incorrectColor =
      Color(0xFFEF4444);

  return _chartCard(
    title:
        'Quiz performance overview (all time)',
    height: 430,
    child: questionAttempts == 0
        ? const Center(
            child: Text(
              'No student quiz answers are available yet.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color:
                    AdminTheme.textMuted,
                fontSize: 12,
              ),
            ),
          )
        : Column(
            children: [
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  metric(
                    value:
                        '$questionAttempts',
                    label:
                        'Question answers',
                  ),
                  metric(
                    value:
                        '$uniqueStudents',
                    label:
                        'Unique students',
                  ),
                  metric(
                    value:
                        '$completedQuizzes',
                    label:
                        'Completed quizzes',
                  ),
                  metric(
                    value:
                        '${averageScorePercentage.toStringAsFixed(1)}%',
                    label:
                        'Average score',
                  ),
                ],
              ),

              const SizedBox(height: 14),

              Wrap(
  alignment: WrapAlignment.center,
  spacing: 16,
  runSpacing: 8,
  children: [
    _legendItem(
      'Correct answers ($correctAttempts)',
      correctColor,
    ),
    _legendItem(
      'Incorrect answers ($incorrectAttempts)',
      incorrectColor,
    ),
  ],
),

const SizedBox(height: 12),

Expanded(
  child: Center(
    child: SizedBox(
      width: 205,
      height: 205,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            PieChartData(
              sectionsSpace: 3,
              centerSpaceRadius: 46,
              startDegreeOffset: -90,
              pieTouchData: PieTouchData(
                enabled: true,
              ),
              sections: [
                PieChartSectionData(
                  value: correctAttempts.toDouble(),
                  color: correctColor,
                  radius: 57,
                  title: correctAttempts > 0
                      ? '$correctAttempts'
                      : '',
                  titleStyle: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                PieChartSectionData(
                  value: incorrectAttempts.toDouble(),
                  color: incorrectColor,
                  radius: 57,
                  title: incorrectAttempts > 0
                      ? '$incorrectAttempts'
                      : '',
                  titleStyle: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            swapAnimationDuration:
                const Duration(milliseconds: 900),
            swapAnimationCurve: Curves.easeOutCubic,
          ),

          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${correctAnswerRate.toStringAsFixed(1)}%',
                style: const TextStyle(
                  color: AdminTheme.textPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Text(
                'Correct',
                style: TextStyle(
                  color: AdminTheme.textMuted,
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  ),
),
            ],
          ),
  );
}

Widget _quizActivityChart() {
  final rows =
      (_analytics?['quizActivityDaily']
                  as List? ??
              const [])
          .whereType<Map>()
          .map(
            (item) =>
                Map<String, dynamic>.from(
              item,
            ),
          )
          .toList();

  int readInt(
    Map<String, dynamic> row,
    String key,
  ) {
    final value = row[key];

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  final labels = rows
      .map(
        (row) => _shortDate(
          row['date']?.toString(),
        ),
      )
      .toList();

  final correctValues = rows
      .map(
        (row) => readInt(
          row,
          'correct',
        ).toDouble(),
      )
      .toList();

  final incorrectValues = rows
      .map(
        (row) => readInt(
          row,
          'incorrect',
        ).toDouble(),
      )
      .toList();

  final allValues = <double>[
    ...correctValues,
    ...incorrectValues,
  ];

  final highestValue =
      allValues.fold<double>(
    0,
    (current, value) =>
        current > value
            ? current
            : value,
  );

  final hasData =
      allValues.any(
    (value) => value > 0,
  );

  const correctColor =
      Color(0xFF22C55E);

  const incorrectColor =
      Color(0xFFEF4444);

  return _chartCard(
    title: 'Quiz activity (7 days)',
    height: 350,
    child: !hasData
        ? const Center(
            child: Text(
              'No quiz answers were submitted during the last 7 days.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color:
                    AdminTheme.textMuted,
                fontSize: 12,
              ),
            ),
          )
        : Column(
            children: [
              Wrap(
                spacing: 18,
                runSpacing: 8,
                children: [
                  _legendItem(
                    'Correct answers',
                    correctColor,
                  ),
                  _legendItem(
                    'Incorrect answers',
                    incorrectColor,
                  ),
                ],
              ),

              const SizedBox(height: 14),

              Expanded(
                child: BarChart(
                  BarChartData(
                    maxY: highestValue < 1
                        ? 4
                        : highestValue + 1,

                    alignment:
                        BarChartAlignment
                            .spaceAround,

                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine:
                          (_) => FlLine(
                        color: AdminTheme.border
                            .withValues(
                          alpha: 0.8,
                        ),
                        strokeWidth: 1,
                      ),
                    ),

                    borderData:
                        FlBorderData(
                      show: false,
                    ),

                    barTouchData:
                        BarTouchData(
                      enabled: true,
                      touchTooltipData:
                          BarTouchTooltipData(
                        fitInsideHorizontally:
                            true,
                        fitInsideVertically:
                            true,
                        tooltipPadding:
                            const EdgeInsets
                                .symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        tooltipMargin: 8,
                        getTooltipItem: (
                          group,
                          groupIndex,
                          rod,
                          rodIndex,
                        ) {
                          final index =
                              group.x.toInt();

                          if (index < 0 ||
                              index >=
                                  labels.length) {
                            return null;
                          }

                          final type =
                              rodIndex == 0
                                  ? 'Correct'
                                  : 'Incorrect';

                          return BarTooltipItem(
                            '${labels[index]}\n'
                            '$type: ${rod.toY.toInt()}',
                            const TextStyle(
                              color:
                                  Colors.white,
                              fontSize: 10,
                              fontWeight:
                                  FontWeight
                                      .w700,
                              height: 1.35,
                            ),
                          );
                        },
                      ),
                    ),

                    titlesData:
                        FlTitlesData(
                      topTitles:
                          const AxisTitles(
                        sideTitles:
                            SideTitles(
                          showTitles: false,
                        ),
                      ),

                      rightTitles:
                          const AxisTitles(
                        sideTitles:
                            SideTitles(
                          showTitles: false,
                        ),
                      ),

                      leftTitles:
                          AxisTitles(
                        sideTitles:
                            SideTitles(
                          showTitles: true,
                          reservedSize: 30,
                          getTitlesWidget:
                              (value, _) {
                            return Text(
                              value
                                  .toInt()
                                  .toString(),
                              style:
                                  const TextStyle(
                                color:
                                    AdminTheme
                                        .textMuted,
                                fontSize: 9,
                              ),
                            );
                          },
                        ),
                      ),

                      bottomTitles:
                          AxisTitles(
                        sideTitles:
                            SideTitles(
                          showTitles: true,
                          interval: 1,
                          reservedSize: 30,
                          getTitlesWidget:
                              (value, meta) {
                            final index =
                                value.toInt();

                            if (index < 0 ||
                                index >=
                                    labels.length) {
                              return const SizedBox
                                  .shrink();
                            }

                            return SideTitleWidget(
                              axisSide:
                                  meta.axisSide,
                              space: 7,
                              child: Text(
                                labels[index],
                                style:
                                    const TextStyle(
                                  color:
                                      AdminTheme
                                          .textMuted,
                                  fontSize: 9,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),

                    barGroups:
                        List.generate(
                      rows.length,
                      (index) =>
                          BarChartGroupData(
                        x: index,
                        barsSpace: 5,
                        barRods: [
                          BarChartRodData(
                            toY:
                                correctValues[
                                    index],
                            width: 12,
                            color:
                                correctColor,
                            borderRadius:
                                const BorderRadius
                                    .vertical(
                              top:
                                  Radius.circular(
                                5,
                              ),
                            ),
                          ),
                          BarChartRodData(
                            toY:
                                incorrectValues[
                                    index],
                            width: 12,
                            color:
                                incorrectColor,
                            borderRadius:
                                const BorderRadius
                                    .vertical(
                              top:
                                  Radius.circular(
                                5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  swapAnimationDuration:
                      const Duration(
                    milliseconds: 900,
                  ),
                  swapAnimationCurve:
                      Curves.easeOutCubic,
                ),
              ),
            ],
          ),
  );
}


 Widget _plansChart() {
  final saved =
      (_analytics?['savedPlansDaily']
                  as List? ??
              const [])
          .whereType<Map>()
          .map(
            (item) =>
                Map<String, dynamic>.from(
              item,
            ),
          )
          .toList();

  final labels = saved
      .map(
        (item) => _shortDate(
          item['date']?.toString(),
        ),
      )
      .toList();

  final savedValues = saved
      .map(
        (item) {
          final value = item['count'];

          if (value is num) {
            return value.toDouble();
          }

          return double.tryParse(
                value?.toString() ?? '',
              ) ??
              0;
        },
      )
      .toList();

  final maxY =
      savedValues.fold<double>(
    0,
    (current, value) =>
        current > value
            ? current
            : value,
  );

  final hasData = savedValues.any(
    (value) => value > 0,
  );

  const savedColor =
      Color(0xFF8B5CF6);

  return _chartCard(
    title:
        'Saved plans activity (7 days)',
    child: !hasData
        ? const Center(
            child: Padding(
              padding:
                  EdgeInsets.all(12),
              child: Text(
                'No plans were saved during the last 7 days.',
                textAlign:
                    TextAlign.center,
                style: TextStyle(
                  color:
                      AdminTheme.textMuted,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
            ),
          )
        : Column(
            children: [
              _legendItem(
                'Saved plans',
                savedColor,
              ),

              const SizedBox(height: 12),

              Expanded(
                child: BarChart(
                  BarChartData(
                    maxY: maxY < 1
                        ? 4
                        : maxY + 1,

                    alignment:
                        BarChartAlignment
                            .spaceAround,

                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine:
                          false,
                      getDrawingHorizontalLine:
                          (_) => FlLine(
                        color: AdminTheme
                            .border
                            .withValues(
                          alpha: 0.8,
                        ),
                        strokeWidth: 1,
                      ),
                    ),

                    borderData:
                        FlBorderData(
                      show: false,
                    ),

                    barTouchData:
                        BarTouchData(
                      enabled: true,
                      touchTooltipData:
                          BarTouchTooltipData(
                        fitInsideHorizontally:
                            true,
                        fitInsideVertically:
                            true,
                        tooltipPadding:
                            const EdgeInsets
                                .symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        tooltipMargin: 8,
                        getTooltipItem: (
                          group,
                          groupIndex,
                          rod,
                          rodIndex,
                        ) {
                          final index =
                              group.x.toInt();

                          if (index < 0 ||
                              index >=
                                  labels.length) {
                            return null;
                          }

                          return BarTooltipItem(
                            '${labels[index]}\n'
                            'Saved: ${rod.toY.toInt()}',
                            const TextStyle(
                              color:
                                  Colors.white,
                              fontWeight:
                                  FontWeight
                                      .w700,
                              fontSize: 10,
                              height: 1.35,
                            ),
                          );
                        },
                      ),
                    ),

                    titlesData:
                        FlTitlesData(
                      topTitles:
                          const AxisTitles(
                        sideTitles:
                            SideTitles(
                          showTitles: false,
                        ),
                      ),

                      rightTitles:
                          const AxisTitles(
                        sideTitles:
                            SideTitles(
                          showTitles: false,
                        ),
                      ),

                      leftTitles:
                          AxisTitles(
                        sideTitles:
                            SideTitles(
                          showTitles: true,
                          reservedSize: 30,
                          getTitlesWidget:
                              (value, _) {
                            return Text(
                              value
                                  .toInt()
                                  .toString(),
                              style:
                                  const TextStyle(
                                color:
                                    AdminTheme
                                        .textMuted,
                                fontSize: 10,
                              ),
                            );
                          },
                        ),
                      ),

                      bottomTitles:
                          AxisTitles(
                        sideTitles:
                            SideTitles(
                          showTitles: true,
                          interval: 1,
                          reservedSize: 28,
                          getTitlesWidget:
                              (value, meta) {
                            final index =
                                value.toInt();

                            if (index < 0 ||
                                index >=
                                    labels.length) {
                              return const SizedBox
                                  .shrink();
                            }

                            return SideTitleWidget(
                              axisSide:
                                  meta.axisSide,
                              space: 7,
                              child: Text(
                                labels[index],
                                style:
                                    const TextStyle(
                                  color:
                                      AdminTheme
                                          .textMuted,
                                  fontSize: 9,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),

                    barGroups:
                        List.generate(
                      savedValues.length,
                      (index) =>
                          BarChartGroupData(
                        x: index,
                        barRods: [
                          BarChartRodData(
                            toY:
                                savedValues[
                                    index],
                            width: 18,
                            gradient:
                                const LinearGradient(
                              begin: Alignment
                                  .bottomCenter,
                              end: Alignment
                                  .topCenter,
                              colors: [
                                Color(
                                  0xFF6D3AEF,
                                ),
                                Color(
                                  0xFF8B5CF6,
                                ),
                                Color(
                                  0xFFA78BFA,
                                ),
                              ],
                            ),
                            borderRadius:
                                const BorderRadius
                                    .vertical(
                              top:
                                  Radius.circular(
                                6,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  swapAnimationDuration:
                      const Duration(
                    milliseconds: 900,
                  ),
                  swapAnimationCurve:
                      Curves.easeOutCubic,
                ),
              ),
            ],
          ),
  );
}

  Widget _usersChart() {
    final rawRows = (_analytics?['usersByRole'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    int readCount(Map<String, dynamic> row) {
      final value = row['count'];
      if (value is num) return value.toInt();
      return int.tryParse(value?.toString() ?? '') ?? 0;
    }

    String normalizeRole(dynamic value) {
      final role = (value ?? 'unknown')
          .toString()
          .trim()
          .toLowerCase();
      return role.isEmpty ? 'unknown' : role;
    }

    const roleOrder = <String>[
      'visitor',
      'student',
      'family',
      'guide',
      'vendor',
      'admin',
    ];

    final rows = rawRows
        .map(
          (row) => <String, dynamic>{
            ...row,
            'label': normalizeRole(row['label']),
            'count': readCount(row),
          },
        )
        .where((row) => (row['count'] as int) > 0)
        .toList()
      ..sort((a, b) {
        final aRole = a['label'].toString();
        final bRole = b['label'].toString();
        final aIndex = roleOrder.indexOf(aRole);
        final bIndex = roleOrder.indexOf(bRole);

        if (aIndex == -1 && bIndex == -1) {
          return aRole.compareTo(bRole);
        }
        if (aIndex == -1) return 1;
        if (bIndex == -1) return -1;
        return aIndex.compareTo(bIndex);
      });

    const roleColors = <String, Color>{
      'visitor': Color(0xFF3B82F6),
      'student': Color(0xFFEC4899),
      'family': Color(0xFF14B8A6),
      'guide': Color(0xFF8B5CF6),
      'vendor': Color(0xFFF59E0B),
      'admin': Color(0xFF64748B),
      'unknown': Color(0xFF94A3B8),
    };

    const fallbackColors = <Color>[
      Color(0xFF06B6D4),
      Color(0xFF84CC16),
      Color(0xFFF97316),
      Color(0xFF6366F1),
    ];

    Color colorForRole(String role, int index) {
      return roleColors[role] ??
          fallbackColors[index % fallbackColors.length];
    }

    String roleLabel(String role) {
      switch (role) {
        case 'visitor':
          return 'Visitor';
        case 'student':
          return 'Student';
        case 'family':
          return 'Family';
        case 'guide':
          return 'Guide';
        case 'vendor':
          return 'Vendor';
        case 'admin':
          return 'Admin';
        default:
          if (role.isEmpty) return 'Unknown';
          return '${role[0].toUpperCase()}${role.substring(1)}';
      }
    }

    final total = rows.fold<int>(
      0,
      (sum, row) => sum + (row['count'] as int),
    );

    return _chartCard(
      title: 'Users by role',
      child: rows.isEmpty
          ? const Center(
              child: Text(
                'No users yet',
                style: TextStyle(
                  color: AdminTheme.textMuted,
                ),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          sectionsSpace: 3,
                          centerSpaceRadius: 46,
                          startDegreeOffset: -90,
                          pieTouchData: PieTouchData(
                            enabled: true,
                          ),
                          sections: List.generate(
                            rows.length,
                            (index) {
                              final role =
                                  rows[index]['label'].toString();
                              final count =
                                  (rows[index]['count'] as int);

                              return PieChartSectionData(
                                value: count.toDouble(),
                                color: colorForRole(role, index),
                                title: '$count',
                                radius: 55,
                                titleStyle: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 11,
                                ),
                              );
                            },
                          ),
                        ),
                        swapAnimationDuration:
                            const Duration(milliseconds: 900),
                        swapAnimationCurve:
                            Curves.easeOutCubic,
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$total',
                            style: const TextStyle(
                              color: AdminTheme.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const Text(
                            'Users',
                            style: TextStyle(
                              color: AdminTheme.textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 14,
                  runSpacing: 7,
                  children: List.generate(
                    rows.length,
                    (index) {
                      final role =
                          rows[index]['label'].toString();
                      final count =
                          rows[index]['count'] as int;

                      return _legendItem(
                        '${roleLabel(role)} ($count)',
                        colorForRole(role, index),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _ratingsChart() {
  final overview =
      _analytics?[
                  'landmarkReviewOverview']
              is Map
          ? Map<String, dynamic>.from(
              _analytics![
                      'landmarkReviewOverview']
                  as Map,
            )
          : <String, dynamic>{};

  int readInt(String key) {
    final value = overview[key];

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  double readDouble(String key) {
    final value = overview[key];

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  final totalReviews =
      readInt('totalReviews');

  final averageRating =
      readDouble('averageRating');

  final positiveReviews =
      readInt('positiveReviews');

  final neutralReviews =
      readInt('neutralReviews');

  final negativeReviews =
      readInt('negativeReviews');

  final positivePercentage =
      readDouble(
        'positivePercentage',
      );

  Widget metricCard({
    required String value,
    required String label,
  }) {
    return Container(
      width: 112,
      padding:
          const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: AdminTheme.accentLight
            .withValues(
          alpha: 0.4,
        ),
        borderRadius:
            BorderRadius.circular(12),
        border: Border.all(
          color: AdminTheme.border,
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color:
                  AdminTheme.textPrimary,
              fontSize: 18,
              fontWeight:
                  FontWeight.w900,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              color:
                  AdminTheme.textMuted,
              fontSize: 9,
              fontWeight:
                  FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  const positiveColor =
      Color(0xFF22C55E);

  const neutralColor =
      Color(0xFFF59E0B);

  const negativeColor =
      Color(0xFFEF4444);

  return _chartCard(
    title:
        'Landmark review overview (all time)',
    height: 410,
    child: totalReviews == 0
        ? const Center(
            child: Text(
              'No landmark reviews are available yet.',
              style: TextStyle(
                color:
                    AdminTheme.textMuted,
              ),
            ),
          )
        : Column(
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  metricCard(
                    value:
                        '${averageRating.toStringAsFixed(2)} / 5',
                    label:
                        'Average rating',
                  ),
                  metricCard(
                    value:
                        '$totalReviews',
                    label:
                        'Total reviews',
                  ),
                  metricCard(
                    value:
                        '${positivePercentage.toStringAsFixed(1)}%',
                    label:
                        'Positive reviews',
                  ),
                ],
              ),

              const SizedBox(height: 14),

              Wrap(
  alignment: WrapAlignment.center,
  spacing: 14,
  runSpacing: 8,
  children: [
    _legendItem(
      'Positive 4–5★ ($positiveReviews)',
      positiveColor,
    ),
    _legendItem(
      'Neutral 3★ ($neutralReviews)',
      neutralColor,
    ),
    _legendItem(
      'Negative 1–2★ ($negativeReviews)',
      negativeColor,
    ),
  ],
),

const SizedBox(height: 12),

Expanded(
  child: Center(
    child: SizedBox(
      width: 205,
      height: 205,
      child: PieChart(
        PieChartData(
          sectionsSpace: 3,
          centerSpaceRadius: 42,
          startDegreeOffset: -90,
          pieTouchData: PieTouchData(
            enabled: true,
          ),
          sections: [
            PieChartSectionData(
              value: positiveReviews.toDouble(),
              color: positiveColor,
              radius: 55,
              title:
                  positiveReviews > 0 ? '$positiveReviews' : '',
              titleStyle: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
            PieChartSectionData(
              value: neutralReviews.toDouble(),
              color: neutralColor,
              radius: 55,
              title:
                  neutralReviews > 0 ? '$neutralReviews' : '',
              titleStyle: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
            PieChartSectionData(
              value: negativeReviews.toDouble(),
              color: negativeColor,
              radius: 55,
              title:
                  negativeReviews > 0 ? '$negativeReviews' : '',
              titleStyle: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        swapAnimationDuration:
            const Duration(milliseconds: 900),
        swapAnimationCurve: Curves.easeOutCubic,
      ),
    ),
  ),
),
            ],
          ),
  );
}


  Widget _topLandmarksChart() {
  final rows =
      (_analytics?['topRatedLandmarks']
                  as List? ??
              const [])
          .whereType<Map>()
          .map(
            (item) =>
                Map<String, dynamic>.from(
              item,
            ),
          )
          .toList();

  double readRating(
    Map<String, dynamic> row,
  ) {
    final value =
        row['averageRating'];

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  int readReviewCount(
    Map<String, dynamic> row,
  ) {
    final value =
        row['reviewCount'];

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  return _chartCard(
    title:
        'Top-rated landmarks (all time)',
    height: 330,
    child: rows.isEmpty
        ? const Center(
            child: Text(
              'No landmark rating data is available yet.',
              textAlign:
                  TextAlign.center,
              style: TextStyle(
                color:
                    AdminTheme.textMuted,
              ),
            ),
          )
        : ListView.separated(
            padding:
                const EdgeInsets.only(
              right: 6,
            ),
            itemCount: rows.length,
            separatorBuilder:
                (_, __) =>
                    const SizedBox(
              height: 15,
            ),
            itemBuilder:
                (context, index) {
              final row =
                  rows[index];

              final name =
                  (row['label'] ??
                          'Landmark')
                      .toString();

              final rating =
                  readRating(row);

              final reviewCount =
                  readReviewCount(row);

              final progress =
                  (rating / 5)
                      .clamp(
                    0.0,
                    1.0,
                  );

              return Row(
                crossAxisAlignment:
                    CrossAxisAlignment
                        .center,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment:
                        Alignment.center,
                    decoration:
                        BoxDecoration(
                      color: AdminTheme
                          .accentLight,
                      borderRadius:
                          BorderRadius
                              .circular(
                        9,
                      ),
                    ),
                    child: Text(
                      '${index + 1}',
                      style:
                          const TextStyle(
                        color: AdminTheme
                            .accent,
                        fontSize: 11,
                        fontWeight:
                            FontWeight
                                .w900,
                      ),
                    ),
                  ),

                  const SizedBox(
                    width: 12,
                  ),

                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment
                              .start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow:
                              TextOverflow
                                  .ellipsis,
                          style:
                              const TextStyle(
                            color:
                                AdminTheme
                                    .textPrimary,
                            fontSize: 11,
                            fontWeight:
                                FontWeight
                                    .w700,
                          ),
                        ),

                        const SizedBox(
                          height: 7,
                        ),

                        ClipRRect(
                          borderRadius:
                              BorderRadius
                                  .circular(
                            20,
                          ),
                          child:
                              LinearProgressIndicator(
                            value:
                                progress,
                            minHeight:
                                10,
                            backgroundColor:
                                AdminTheme
                                    .accentLight
                                    .withValues(
                              alpha: 0.45,
                            ),
                            valueColor:
                                const AlwaysStoppedAnimation<
                                    Color>(
                              Color(
                                0xFFF59E0B,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(
                    width: 14,
                  ),

                  SizedBox(
                    width: 92,
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment
                              .end,
                      children: [
                        Text(
                          '${rating.toStringAsFixed(2)} ★',
                          style:
                              const TextStyle(
                            color:
                                Color(
                              0xFFB26A00,
                            ),
                            fontSize: 12,
                            fontWeight:
                                FontWeight
                                    .w900,
                          ),
                        ),
                        Text(
                          '$reviewCount ${reviewCount == 1 ? 'review' : 'reviews'}',
                          style:
                              const TextStyle(
                            color:
                                AdminTheme
                                    .textMuted,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
  );
}

  String _shortDate(String? raw) {
    if (raw == null || raw.length < 10) return raw ?? '';
    try {
      final d = DateTime.parse(raw);
      return DateFormat('MM/dd').format(d);
    } catch (_) {
      return raw.substring(5);
    }
  }
}