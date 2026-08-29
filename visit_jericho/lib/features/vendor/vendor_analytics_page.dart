import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_palette.dart';
import '../../data/vendor_service.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../auth/auth_locale.dart';
import 'vendor_side_menu.dart';

class VendorAnalyticsPage extends ConsumerStatefulWidget {
  const VendorAnalyticsPage({
    super.key,
  });

  @override
  ConsumerState<VendorAnalyticsPage> createState() =>
      _VendorAnalyticsPageState();
}

class _VendorAnalyticsPageState
    extends ConsumerState<VendorAnalyticsPage> {
  final VendorService _vendor = VendorService();

  final GlobalKey<ScaffoldState> _scaffoldKey =
      GlobalKey<ScaffoldState>();

  Map<String, dynamic> _summary = {};
  Map<String, dynamic> _analytics = {};

  bool _loading = true;
  String? _error;

  static const Color _accent = Color(0xFF0D9488);
  static const Color _grossColor = Color(0xFF2563EB);
  static const Color _refundedColor = Color(0xFFEF4444);
  static const Color _netColor = Color(0xFF16A34A);

  static const List<String> _statusKeys = [
    'pending',
    'accepted',
    'preparing',
    'ready',
    'out_for_delivery',
    'completed',
    'rejected',
    'cancelled',
  ];

  bool get _isArabic =>
      ref.read(authLanguageProvider) == AuthLanguage.ar;

  String _t(
    String en,
    String ar,
  ) {
    return _isArabic ? ar : en;
  }

  Map<String, dynamic> _map(
    dynamic value,
  ) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return {};
  }

  List<Map<String, dynamic>> _list(
    dynamic value,
  ) {
    if (value is! List) {
      return [];
    }

    return value
        .whereType<Map>()
        .map(
          (item) => Map<String, dynamic>.from(item),
        )
        .toList();
  }

  double _number(
    dynamic value,
  ) {
    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
          value?.toString() ?? '',
        ) ??
        0;
  }

  String _money(
    dynamic value,
  ) {
    return _number(value).toStringAsFixed(2);
  }

  String _shortDate(
    dynamic value,
  ) {
    final date = DateTime.tryParse(
      value?.toString() ?? '',
    );

    if (date == null) {
      return '-';
    }

    return '${date.day}/${date.month}';
  }

  List<Map<String, dynamic>> get _ordersDaily {
    return _list(
      _analytics['ordersDaily'],
    );
  }

  Map<String, dynamic> get _ordersByStatus {
    return _map(
      _analytics['ordersByStatus'],
    );
  }

  List<Map<String, dynamic>> get _earningsDaily {
    return _list(
      _analytics['earningsDaily'],
    );
  }

  Map<String, dynamic> get _period {
    return _map(
      _analytics['period'],
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    final prefs =
        await SharedPreferences.getInstance();

    final token =
        prefs.getString('access_token');

    if (token == null || token.isEmpty) {
      if (!mounted) {
        return;
      }

      context.go('/signin');
      return;
    }

    try {
      final response =
          await _vendor.getFinanceSummary(
        token,
      );

      if (!mounted) {
        return;
      }

      if (response.statusCode == 200 &&
          response.data is Map) {
        final data =
            Map<String, dynamic>.from(
          response.data as Map,
        );

        setState(() {
          _summary = _map(
            data['summary'],
          );

          _analytics = _map(
            data['analytics'],
          );

          _loading = false;
        });

        return;
      }

      setState(() {
        _loading = false;

        _error = _t(
          'Could not load vendor analytics.',
          'تعذر تحميل تحليلات المتجر.',
        );
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;

        _error = _t(
          'Could not load vendor analytics: $error',
          'تعذر تحميل تحليلات المتجر: $error',
        );
      });
    }
  }

  void _openMenu(
    bool isArabic,
  ) {
    final scaffold =
        _scaffoldKey.currentState;

    if (isArabic) {
      scaffold?.openEndDrawer();
    } else {
      scaffold?.openDrawer();
    }
  }

  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/vendor');
    }
  }

  void _goToVendorTab(
    int index,
  ) {
    context.go(
      '/vendor?tab=$index',
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    final palette =
        context.palette;

    final isArabic =
        ref.watch(authLanguageProvider) ==
            AuthLanguage.ar;

    final sideMenu = VendorSideMenu(
      isArabic: isArabic,
      selectedIndex: -1,
      onSelectTab: _goToVendorTab,
    );

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor:
          palette.background,

      drawer:
          isArabic ? null : sideMenu,

      endDrawer:
          isArabic ? sideMenu : null,

      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          color: _accent,

          child: ListView(
            physics:
                const AlwaysScrollableScrollPhysics(),

            padding:
                const EdgeInsets.fromLTRB(
              20,
              14,
              20,
              28,
            ),

            children: [
              _header(
                palette,
                isArabic,
              ),

              const SizedBox(
                height: 16,
              ),

              if (_loading)
                const Padding(
                  padding:
                      EdgeInsets.all(60),
                  child: Center(
                    child:
                        CircularProgressIndicator(),
                  ),
                )
              else if (_error != null)
                _errorCard(
                  _error!,
                )
              else ...[
                _periodCard(),

                const SizedBox(
                  height: 14,
                ),

                _summaryCards(),

                const SizedBox(
                  height: 14,
                ),

                _ordersBarChart(),

                const SizedBox(
                  height: 14,
                ),

                _statusDonutChart(),

                const SizedBox(
                  height: 14,
                ),

                _earningsLineChart(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(
    AppPalette palette,
    bool isArabic,
  ) {
    return Row(
      children: [
        _headerButton(
          palette: palette,
          tooltip: _t(
            'Menu',
            'القائمة',
          ),
          icon: Icons.menu_rounded,
          onPressed: () {
            _openMenu(
              isArabic,
            );
          },
        ),

        const SizedBox(
          width: 8,
        ),

        _headerButton(
          palette: palette,
          tooltip: _t(
            'Back',
            'رجوع',
          ),
          icon: isArabic
              ? Icons.arrow_forward_rounded
              : Icons.arrow_back_rounded,
          onPressed: _goBack,
        ),

        const SizedBox(
          width: 10,
        ),

       const Spacer(),

        const SizedBox(
          width: 8,
        ),

        const AppTopControls(
          compact: true,
        ),
      ],
    );
  }

  Widget _headerButton({
    required AppPalette palette,
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return Container(
      width: 44,
      height: 44,

      decoration: BoxDecoration(
        color: palette.surface,

        borderRadius:
            BorderRadius.circular(
          14,
        ),

        border: Border.all(
          color: palette.borderLight,
        ),
      ),

      child: IconButton(
        padding: EdgeInsets.zero,
        tooltip: tooltip,
        onPressed: onPressed,

        icon: Icon(
          icon,
          color: _accent,
          size: 24,
        ),
      ),
    );
  }

  Widget _periodCard() {
    final palette =
        context.palette;

    final from =
        (_period['from'] ?? '-')
            .toString();

    final to =
        (_period['to'] ?? '-')
            .toString();

    return Container(
      width: double.infinity,

      padding:
          const EdgeInsets.all(
        16,
      ),

      decoration:
          AppSurface.card(
        context,
        radius: 18,
      ),

      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,

            decoration: BoxDecoration(
              color:
                  _accent.withValues(
                alpha: 0.12,
              ),

              borderRadius:
                  BorderRadius.circular(
                14,
              ),
            ),

            child: const Icon(
              Icons.date_range_rounded,
              color: _accent,
            ),
          ),

          const SizedBox(
            width: 12,
          ),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Text(
                  _t(
                    'Analytics period',
                    'فترة التحليلات',
                  ),

                  style: TextStyle(
                    color:
                        palette.textMuted,
                    fontSize: 12,
                    fontWeight:
                        FontWeight.w600,
                  ),
                ),

                const SizedBox(
                  height: 3,
                ),

                Text(
                  '$from  →  $to',

                  style: TextStyle(
                    color:
                        palette.textPrimary,
                    fontSize: 15,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),

          IconButton(
            tooltip: _t(
              'Refresh',
              'تحديث',
            ),

            onPressed: _load,

            icon: const Icon(
              Icons.refresh_rounded,
              color: _accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCards() {
    final currency =
        (_summary['currency'] ??
                'ILS')
            .toString();

    return LayoutBuilder(
      builder: (
        context,
        constraints,
      ) {
        final cardWidth =
            (constraints.maxWidth -
                    12) /
                2;

        return Wrap(
          spacing: 12,
          runSpacing: 12,

          children: [
            SizedBox(
              width: cardWidth,

              child: _smallStatCard(
                title: _t(
                  'Net earnings',
                  'صافي الأرباح',
                ),

                value:
                    '${_money(_summary['netBalance'])} '
                    '$currency',

                icon:
                    Icons.wallet_rounded,

                color: _netColor,
              ),
            ),

            SizedBox(
              width: cardWidth,

              child: _smallStatCard(
                title: _t(
                  'Total received',
                  'إجمالي المقبوض',
                ),

                value:
                    '${_money(_summary['totalReceived'])} '
                    '$currency',

                icon: Icons
                    .arrow_downward_rounded,

                color: _grossColor,
              ),
            ),

            SizedBox(
              width: cardWidth,

              child: _smallStatCard(
                title: _t(
                  'Total refunded',
                  'إجمالي المسترجع',
                ),

                value:
                    '${_money(_summary['totalRefunded'])} '
                    '$currency',

                icon: Icons
                    .arrow_upward_rounded,

                color: _refundedColor,
              ),
            ),

            SizedBox(
              width: cardWidth,

              child: _smallStatCard(
                title: _t(
                  'Admin commission '
                  '(${_money(_summary['commissionPercent'])}%)',
                  'عمولة الإدارة '
                  '(${_money(_summary['commissionPercent'])}%)',
                ),

                value:
                    '${_money(_summary['adminCommission'])} '
                    '$currency',

                icon:
                    Icons.percent_rounded,

                color: _accent,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _smallStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    final palette =
        context.palette;

    return Container(
      padding:
          const EdgeInsets.all(
        15,
      ),

      decoration:
          AppSurface.card(
        context,
        radius: 18,
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Container(
            width: 38,
            height: 38,

            decoration: BoxDecoration(
              color:
                  color.withValues(
                alpha: 0.12,
              ),

              borderRadius:
                  BorderRadius.circular(
                12,
              ),
            ),

            child: Icon(
              icon,
              color: color,
              size: 21,
            ),
          ),

          const SizedBox(
            height: 10,
          ),

          Text(
            value,
            maxLines: 1,
            overflow:
                TextOverflow.ellipsis,

            style: TextStyle(
              color:
                  palette.textPrimary,
              fontSize: 17,
              fontWeight:
                  FontWeight.w800,
            ),
          ),

          const SizedBox(
            height: 3,
          ),

          Text(
            title,
            maxLines: 1,
            overflow:
                TextOverflow.ellipsis,

            style: TextStyle(
              color:
                  palette.textMuted,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ordersBarChart() {
    final palette =
        context.palette;

    final rows =
        _ordersDaily;

    final values = rows
        .map(
          (row) => _number(
            row['orders'],
          ),
        )
        .toList();

    final highestValue =
        values.fold<double>(
      0,
      (
        first,
        second,
      ) {
        return first > second
            ? first
            : second;
      },
    );

    final maxY =
        highestValue <= 0
            ? 4.0
            : highestValue
                    .ceilToDouble() +
                1;

    final hasData =
        values.any(
      (value) => value > 0,
    );

    return _chartCard(
      icon:
          Icons.bar_chart_rounded,

      title: _t(
        'Orders During Last 7 Days',
        'الطلبات خلال آخر 7 أيام',
      ),

      subtitle: _t(
        'Daily orders received by your shop',
        'عدد الطلبات اليومية التي استلمها متجرك',
      ),

      badge:
          '${_analytics['totalOrders7d'] ?? 0}',

      child: Column(
        children: [
          SizedBox(
            height: 235,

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
                      (
                    value,
                  ) {
                    return FlLine(
                      color: palette
                          .borderLight,

                      strokeWidth: 1,
                    );
                  },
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

                    getTooltipItem: (
                      group,
                      groupIndex,
                      rod,
                      rodIndex,
                    ) {
                      final index =
                          group.x;

                      if (index < 0 ||
                          index >=
                              rows.length) {
                        return null;
                      }

                      return BarTooltipItem(
                        '${_shortDate(rows[index]['date'])}\n'
                        '${rod.toY.toInt()} '
                        '${_t('orders', 'طلبات')}',

                        const TextStyle(
                          color:
                              Colors.white,

                          fontSize: 11,

                          fontWeight:
                              FontWeight
                                  .w700,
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
                          30,

                      interval:
                          _axisInterval(
                        maxY,
                      ),

                      getTitlesWidget: (
                        value,
                        meta,
                      ) {
                        return Text(
                          value
                              .toInt()
                              .toString(),

                          style:
                              TextStyle(
                            color: palette
                                .textMuted,

                            fontSize:
                                10,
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

                      reservedSize:
                          32,

                      interval: 1,

                      getTitlesWidget: (
                        value,
                        meta,
                      ) {
                        final index =
                            value
                                .toInt();

                        if (index < 0 ||
                            index >=
                                rows.length) {
                          return const SizedBox
                              .shrink();
                        }

                        return SideTitleWidget(
                          axisSide:
                              meta.axisSide,

                          space: 8,

                          child: Text(
                            _shortDate(
                              rows[index][
                                  'date'],
                            ),

                            style:
                                TextStyle(
                              color: palette
                                  .textMuted,

                              fontSize:
                                  9.5,

                              fontWeight:
                                  FontWeight
                                      .w600,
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
                  (
                    index,
                  ) {
                    return BarChartGroupData(
                      x: index,

                      barRods: [
                        BarChartRodData(
                          toY:
                              values[index],

                          width: 18,

                          color: _accent,

                          borderRadius:
                              const BorderRadius
                                  .vertical(
                            top:
                                Radius.circular(
                              6,
                            ),
                          ),

                          backDrawRodData:
                              BackgroundBarChartRodData(
                            show: true,

                            toY: maxY,

                            color: _accent
                                .withValues(
                              alpha:
                                  0.07,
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
                milliseconds: 750,
              ),

              swapAnimationCurve:
                  Curves.easeOutCubic,
            ),
          ),

          if (!hasData) ...[
            const SizedBox(
              height: 8,
            ),

            _emptyNote(
              _t(
                'No orders were received during this period.',
                'لم يتم استلام طلبات خلال هذه الفترة.',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusDonutChart() {
    final palette =
        context.palette;

    final values =
        _ordersByStatus;

    final total =
        _statusKeys.fold<double>(
      0,
      (
        sum,
        status,
      ) {
        return sum +
            _number(
              values[status],
            );
      },
    );

    final sections =
        <PieChartSectionData>[];

    if (total <= 0) {
      sections.add(
        PieChartSectionData(
          value: 1,

          color:
              palette.borderLight,

          radius: 55,

          showTitle: false,
        ),
      );
    } else {
      for (final status
          in _statusKeys) {
        final value =
            _number(
          values[status],
        );

        if (value <= 0) {
          continue;
        }

        sections.add(
          PieChartSectionData(
            value: value,

            color:
                _statusColor(
              status,
            ),

            radius: 55,

            showTitle: true,

            title:
                '${((value / total) * 100).round()}%',

            titleStyle:
                const TextStyle(
              color: Colors.white,

              fontSize: 10,

              fontWeight:
                  FontWeight.w800,
            ),
          ),
        );
      }
    }

    return _chartCard(
      icon:
          Icons.donut_large_rounded,

      title: _t(
        'Order Status Overview',
        'نظرة عامة على حالات الطلبات',
      ),

      subtitle: _t(
        'Distribution of your shop orders by status',
        'توزيع طلبات متجرك حسب الحالة',
      ),

      badge:
          total.toInt().toString(),

      child: Column(
        children: [
          SizedBox(
            height: 220,

            child: Stack(
              alignment:
                  Alignment.center,

              children: [
                PieChart(
                  PieChartData(
                    sections:
                        sections,

                    centerSpaceRadius:
                        47,

                    sectionsSpace:
                        3,

                    startDegreeOffset:
                        -90,

                    borderData:
                        FlBorderData(
                      show: false,
                    ),

                    pieTouchData:
                        PieTouchData(
                      enabled:
                          total > 0,
                    ),
                  ),
                ),

                Column(
                  mainAxisSize:
                      MainAxisSize.min,

                  children: [
                    Text(
                      total
                          .toInt()
                          .toString(),

                      style:
                          TextStyle(
                        color: palette
                            .textPrimary,

                        fontSize: 25,

                        fontWeight:
                            FontWeight
                                .w900,
                      ),
                    ),

                    Text(
                      _t(
                        'Orders',
                        'طلبات',
                      ),

                      style:
                          TextStyle(
                        color: palette
                            .textMuted,

                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Wrap(
            spacing: 12,
            runSpacing: 10,

            children:
                _statusKeys.map(
              (
                status,
              ) {
                return _legendItem(
                  color:
                      _statusColor(
                    status,
                  ),

                  label:
                      _statusLabel(
                    status,
                  ),

                  value: _number(
                    values[status],
                  ).toInt().toString(),
                );
              },
            ).toList(),
          ),

          if (total <= 0) ...[
            const SizedBox(
              height: 14,
            ),

            _emptyNote(
              _t(
                'No orders are available for the selected period.',
                'لا توجد طلبات ضمن الفترة المحددة.',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _earningsLineChart() {
  final palette = context.palette;

  final rows = _earningsDaily;

  

  /*
   * صافي حركة الفندور لكل يوم:
   *
   * (المقبوض - المسترجع)
   * × النسبة التي تبقى للفندور.
   *
   * عمولة الإدارة 10%
   * إذن الفندور يأخذ 90%.
   */
  final netMovement = rows
    .map(
      (row) => _number(
        row['netMovement'],
      ),
    )
    .toList();

  final totalMovement =
      netMovement.fold<double>(
    0,
    (
      total,
      value,
    ) =>
        total + value,
  );

  final hasData =
      netMovement.any(
    (value) => value.abs() > 0.001,
  );

  final lowestValue =
      netMovement.fold<double>(
    0,
    (
      lowest,
      value,
    ) {
      return value < lowest
          ? value
          : lowest;
    },
  );

  final highestValue =
      netMovement.fold<double>(
    0,
    (
      highest,
      value,
    ) {
      return value > highest
          ? value
          : highest;
    },
  );

  final range =
      (highestValue - lowestValue)
          .abs();

  final padding =
      range < 10
          ? 2.0
          : range * 0.15;

  final minY =
      lowestValue < 0
          ? lowestValue - padding
          : 0.0;

  final maxY =
      highestValue > 0
          ? highestValue + padding
          : padding;

  final currency =
      (_summary['currency'] ?? 'ILS')
          .toString();

  return _chartCard(
    icon:
        Icons.show_chart_rounded,

    title: _t(
      'Daily Net Movement',
      'صافي الحركة اليومية',
    ),

    subtitle: _t(
      'The amount added to or deducted from your balance each day after refunds and commission',
      'المبلغ الذي زاد أو نقص من رصيدك يوميًا بعد المسترجعات والعمولة',
    ),

    badge:
        '${totalMovement.toStringAsFixed(2)} '
        '$currency',

    child: Column(
      children: [
        _lineLegend(
          color: _netColor,

          label: _t(
            'Daily net movement',
            'صافي الحركة اليومية',
          ),
        ),

        const SizedBox(
          height: 18,
        ),

        SizedBox(
          height: 255,

          child: LineChart(
            LineChartData(
              minX: 0,

              maxX: rows.isEmpty
                  ? 6
                  : (rows.length - 1)
                      .toDouble(),

              minY: minY,
              maxY: maxY,

              gridData:
                  FlGridData(
                show: true,

                drawVerticalLine:
                    false,

                getDrawingHorizontalLine:
                    (
                  value,
                ) {
                  return FlLine(
                    color:
                        palette.borderLight,

                    strokeWidth: 1,
                  );
                },
              ),

              borderData:
                  FlBorderData(
                show: false,
              ),

              /*
               * خط الصفر:
               * ما فوقه زيادة في الرصيد.
               * ما تحته نقصان بسبب Refund.
               */
              extraLinesData:
                  ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(
                    y: 0,

                    color: palette
                        .textMuted
                        .withValues(
                      alpha: 0.45,
                    ),

                    strokeWidth: 1.3,
                  ),
                ],
              ),

              lineTouchData:
                  LineTouchData(
                enabled: true,

                touchTooltipData:
                    LineTouchTooltipData(
                  fitInsideHorizontally:
                      true,

                  fitInsideVertically:
                      true,

                  tooltipPadding:
                      const EdgeInsets
                          .symmetric(
                    horizontal: 11,
                    vertical: 9,
                  ),

                  getTooltipItems: (
                    spots,
                  ) {
                    return spots.map(
                      (
                        spot,
                      ) {
                        final index =
                            spot.x.toInt();

                        final date =
                            index >= 0 &&
                                    index <
                                        rows.length
                                ? _shortDate(
                                    rows[index]
                                        ['date'],
                                  )
                                : '';

                        return LineTooltipItem(
                          '${_t(
                            'Net movement',
                            'صافي الحركة',
                          )}: '
                          '${spot.y.toStringAsFixed(2)} '
                          '$currency\n'
                          '$date',

                          const TextStyle(
                            color:
                                Colors.white,

                            fontSize: 10,

                            fontWeight:
                                FontWeight.w700,
                          ),
                        );
                      },
                    ).toList();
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

                    reservedSize: 45,

                    interval:
                        _axisInterval(
                      (maxY - minY)
                          .abs(),
                    ),

                    getTitlesWidget: (
                      value,
                      meta,
                    ) {
                      return Text(
                        value.toStringAsFixed(
                          value ==
                                  value
                                      .roundToDouble()
                              ? 0
                              : 1,
                        ),

                        style:
                            TextStyle(
                          color: palette
                              .textMuted,

                          fontSize: 9.5,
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

                    reservedSize: 32,

                    interval: 1,

                    getTitlesWidget: (
                      value,
                      meta,
                    ) {
                      final index =
                          value.toInt();

                      if (index < 0 ||
                          index >=
                              rows.length) {
                        return const SizedBox
                            .shrink();
                      }

                      return SideTitleWidget(
                        axisSide:
                            meta.axisSide,

                        space: 8,

                        child: Text(
                          _shortDate(
                            rows[index]
                                ['date'],
                          ),

                          style:
                              TextStyle(
                            color: palette
                                .textMuted,

                            fontSize: 9.5,

                            fontWeight:
                                FontWeight.w600,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              /*
               * خط واحد فقط:
               * صافي الحركة اليومية.
               */
              lineBarsData: [
                _lineData(
                  netMovement,
                  _netColor,
                ),
              ],
            ),

            duration:
                const Duration(
              milliseconds: 800,
            ),

            curve:
                Curves.easeOutCubic,
          ),
        ),

        if (!hasData) ...[
          const SizedBox(
            height: 8,
          ),

          _emptyNote(
            _t(
              'No financial movements occurred during this period.',
              'لا توجد حركات مالية خلال هذه الفترة.',
            ),
          ),
        ],
      ],
    ),
  );
}

  LineChartBarData _lineData(
    List<double> values,
    Color color,
  ) {
    return LineChartBarData(
      spots: List.generate(
        values.length,
        (
          index,
        ) {
          return FlSpot(
            index.toDouble(),
            values[index],
          );
        },
      ),

      isCurved: true,

      curveSmoothness: 0.25,

      color: color,

      barWidth: 3,

      isStrokeCapRound: true,

      dotData:
          const FlDotData(
        show: true,
      ),

      belowBarData:
          BarAreaData(
        show: true,

        color:
            color.withValues(
          alpha: 0.06,
        ),
      ),
    );
  }

  double _axisInterval(
    double maxY,
  ) {
    if (maxY <= 5) {
      return 1;
    }

    if (maxY <= 20) {
      return 5;
    }

    final interval =
        (maxY / 4)
            .ceilToDouble();

    return interval < 1
        ? 1
        : interval;
  }

  Widget _chartCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String badge,
    required Widget child,
  }) {
    final palette =
        context.palette;

    return Container(
      width: double.infinity,

      padding:
          const EdgeInsets.all(
        18,
      ),

      decoration:
          AppSurface.card(
        context,
        radius: 22,
      ),

      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [
          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              Container(
                width: 44,
                height: 44,

                decoration:
                    BoxDecoration(
                  color: _accent
                      .withValues(
                    alpha: 0.12,
                  ),

                  borderRadius:
                      BorderRadius
                          .circular(
                    14,
                  ),
                ),

                child: Icon(
                  icon,
                  color: _accent,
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
                      title,

                      style:
                          TextStyle(
                        color: palette
                            .textPrimary,

                        fontSize: 16,

                        fontWeight:
                            FontWeight
                                .w800,
                      ),
                    ),

                    const SizedBox(
                      height: 3,
                    ),

                    Text(
                      subtitle,

                      style:
                          TextStyle(
                        color: palette
                            .textMuted,

                        fontSize:
                            11.5,

                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(
                width: 8,
              ),

              Container(
                constraints:
                    const BoxConstraints(
                  maxWidth: 110,
                ),

                padding:
                    const EdgeInsets
                        .symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),

                decoration:
                    BoxDecoration(
                  color: _accent
                      .withValues(
                    alpha: 0.1,
                  ),

                  borderRadius:
                      BorderRadius
                          .circular(
                    999,
                  ),
                ),

                child: Text(
                  badge,

                  maxLines: 1,

                  overflow:
                      TextOverflow
                          .ellipsis,

                  style:
                      const TextStyle(
                    color: _accent,

                    fontWeight:
                        FontWeight
                            .w800,

                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(
            height: 20,
          ),

          child,
        ],
      ),
    );
  }

  Widget _legendItem({
    required Color color,
    required String label,
    required String value,
  }) {
    final palette =
        context.palette;

    return Container(
      padding:
          const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),

      decoration:
          BoxDecoration(
        color:
            palette.surfaceElevated,

        borderRadius:
            BorderRadius.circular(
          999,
        ),

        border: Border.all(
          color:
              palette.borderLight,
        ),
      ),

      child: Row(
        mainAxisSize:
            MainAxisSize.min,

        children: [
          Container(
            width: 9,
            height: 9,

            decoration:
                BoxDecoration(
              color: color,

              shape:
                  BoxShape.circle,
            ),
          ),

          const SizedBox(
            width: 6,
          ),

          Text(
            '$label: $value',

            style: TextStyle(
              color:
                  palette.textSecondary,

              fontSize: 10.5,

              fontWeight:
                  FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _lineLegend({
    required Color color,
    required String label,
  }) {
    final palette =
        context.palette;

    return Row(
      mainAxisSize:
          MainAxisSize.min,

      children: [
        Container(
          width: 18,
          height: 4,

          decoration:
              BoxDecoration(
            color: color,

            borderRadius:
                BorderRadius.circular(
              999,
            ),
          ),
        ),

        const SizedBox(
          width: 6,
        ),

        Text(
          label,

          style: TextStyle(
            color:
                palette.textSecondary,

            fontSize: 11,

            fontWeight:
                FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _emptyNote(
    String message,
  ) {
    final palette =
        context.palette;

    return Container(
      width: double.infinity,

      padding:
          const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),

      decoration:
          BoxDecoration(
        color:
            palette.surfaceElevated,

        borderRadius:
            BorderRadius.circular(
          13,
        ),

        border: Border.all(
          color:
              palette.borderLight,
        ),
      ),

      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,

            color:
                palette.textMuted,

            size: 18,
          ),

          const SizedBox(
            width: 8,
          ),

          Expanded(
            child: Text(
              message,

              style: TextStyle(
                color:
                    palette.textMuted,

                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _statusLabel(
    String status,
  ) {
    switch (status) {
      case 'pending':
        return _t(
          'Pending',
          'قيد الانتظار',
        );

      case 'accepted':
        return _t(
          'Accepted',
          'مقبول',
        );

      case 'preparing':
        return _t(
          'Preparing',
          'قيد التجهيز',
        );

      case 'ready':
        return _t(
          'Ready',
          'جاهز',
        );

      case 'out_for_delivery':
        return _t(
          'Out for delivery',
          'خرج للتوصيل',
        );

      case 'completed':
        return _t(
          'Completed',
          'مكتمل',
        );

      case 'rejected':
        return _t(
          'Rejected',
          'مرفوض',
        );

      case 'cancelled':
        return _t(
          'Cancelled',
          'ملغي',
        );

      default:
        return status;
    }
  }

  Color _statusColor(
    String status,
  ) {
    switch (status) {
      case 'pending':
        return const Color(
          0xFFF59E0B,
        );

      case 'accepted':
        return const Color(
          0xFF3B82F6,
        );

      case 'preparing':
        return const Color(
          0xFF8B5CF6,
        );

      case 'ready':
        return const Color(
          0xFF14B8A6,
        );

      case 'out_for_delivery':
        return const Color(
          0xFF6366F1,
        );

      case 'completed':
        return const Color(
          0xFF22C55E,
        );

      case 'rejected':
        return const Color(
          0xFFF97316,
        );

      case 'cancelled':
        return const Color(
          0xFFEF4444,
        );

      default:
        return const Color(
          0xFF64748B,
        );
    }
  }

  Widget _errorCard(
    String message,
  ) {
    final palette =
        context.palette;

    return Container(
      width: double.infinity,

      padding:
          const EdgeInsets.all(
        18,
      ),

      decoration:
          BoxDecoration(
        color: const Color(
          0xFFEF4444,
        ).withValues(
          alpha: 0.08,
        ),

        borderRadius:
            BorderRadius.circular(
          18,
        ),

        border: Border.all(
          color: const Color(
            0xFFEF4444,
          ).withValues(
            alpha: 0.28,
          ),
        ),
      ),

      child: Column(
        children: [
          const Icon(
            Icons.error_outline_rounded,

            color: Color(
              0xFFEF4444,
            ),

            size: 34,
          ),

          const SizedBox(
            height: 10,
          ),

          Text(
            message,

            textAlign:
                TextAlign.center,

            style: TextStyle(
              color:
                  palette.textSecondary,
            ),
          ),

          const SizedBox(
            height: 12,
          ),

          OutlinedButton.icon(
            onPressed: _load,

            icon: const Icon(
              Icons.refresh_rounded,
            ),

            label: Text(
              _t(
                'Try again',
                'إعادة المحاولة',
              ),
            ),
          ),
        ],
      ),
    );
  }
}