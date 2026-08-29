import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'vendor_menu_controller.dart';
import '../../core/app_palette.dart';
import '../../data/vendor_service.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../../shared/vendor_constants.dart';
import '../auth/auth_locale.dart';
import '../../data/vendor_verification_service.dart';
class VendorDashboardPage extends ConsumerStatefulWidget {
  const VendorDashboardPage({
    super.key,
  });

  @override
  ConsumerState<VendorDashboardPage> createState() =>
      _VendorDashboardPageState();
}

class _VendorDashboardPageState
    extends ConsumerState<VendorDashboardPage> {
  final _vendor = VendorService();

final _verificationService =
    VendorVerificationService();

Map<String, dynamic>? _shop;

Map<String, dynamic> _verification = {};
  Map<String, dynamic> _finance = {
  'currency': 'ILS',
  'totalReceived': 0,
  'totalRefunded': 0,
  'grossBalance': 0,
  'commissionRate': 0,
  'commissionPercent': 0,
  'adminCommission': 0,
  'netBalance': 0,
  'paidOrdersCount': 0,
  'refundedOrdersCount': 0,
};

  int _productCount = 0;
  bool _loading = true;
  String? _error;

  bool get _isArabic =>
      ref.watch(authLanguageProvider) ==
      AuthLanguage.ar;

  String _t(
    String en,
    String ar,
  ) =>
      _isArabic ? ar : en;

  String _money(dynamic value) {
    final amount = value is num
        ? value.toDouble()
        : double.tryParse(
              value?.toString() ?? '',
            ) ??
            0;

    return amount.toStringAsFixed(2);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final prefs =
        await SharedPreferences.getInstance();

    final token =
        prefs.getString('access_token');

    if (
      token == null ||
      token.isEmpty
    ) {
      if (!mounted) return;

      context.go('/signin');
      return;
    }

    final shopResp =
        await _vendor.getMyShop(
      token,
    );

    final productsResp =
        await _vendor.listMyProducts(
      token,
    );

    final financeResp =
        await _vendor.getFinanceSummary(
      token,
    );

    final verificationResp =
    await _verificationService
        .getVerification(
  token,
);

    if (!mounted) return;

    if (
      shopResp.statusCode == 200 &&
      shopResp.data is Map
    ) {
      final shopData =
          Map<String, dynamic>.from(
        shopResp.data as Map,
      );

      final shop =
          shopData['shop'] is Map
              ? Map<String, dynamic>.from(
                  shopData['shop'] as Map,
                )
              : null;

      final products =
          productsResp.statusCode == 200 &&
                  productsResp.data is Map
              ? (
                    Map<String, dynamic>.from(
                      productsResp.data as Map,
                    )['products'] as List? ??
                    const []
                  )
              : const [];

     Map<String, dynamic> finance = {
  'currency': 'ILS',
  'totalReceived': 0,
  'totalRefunded': 0,
  'grossBalance': 0,
  'commissionRate': 0,
  'commissionPercent': 0,
  'adminCommission': 0,
  'netBalance': 0,
  'paidOrdersCount': 0,
  'refundedOrdersCount': 0,
};

      if (
        financeResp.statusCode == 200 &&
        financeResp.data is Map
      ) {
        final financeData =
            Map<String, dynamic>.from(
          financeResp.data as Map,
        );

        if (
          financeData['summary'] is Map
        ) {
          finance =
              Map<String, dynamic>.from(
            financeData['summary'] as Map,
          );
        }
      }


      Map<String, dynamic> verification = {};

if (
  verificationResp.statusCode == 200 &&
  verificationResp.data is Map
) {
  final verificationData =
      Map<String, dynamic>.from(
    verificationResp.data as Map,
  );

  if (
    verificationData['verification']
        is Map
  ) {
    verification =
        Map<String, dynamic>.from(
      verificationData[
          'verification'] as Map,
    );
  }
}

      setState(() {
        _shop = shop;
        _productCount =
            products.length;
        _finance = finance;
        _loading = false;
        _verification = verification;
      });
    } else {
      setState(() {
        _error = _t(
          'Could not load shop data',
          'تعذر تحميل بيانات المحل',
        );

        _loading = false;
      });
    }
  }

  Color _statusColor(
    String status,
  ) {
    switch (status) {
      case 'approved':
        return const Color(
          0xFF22C55E,
        );

      case 'rejected':
        return const Color(
          0xFFEF4444,
        );

      case 'suspended':
        return const Color(
          0xFFF59E0B,
        );

      default:
        return const Color(
          0xFF3B82F6,
        );
    }
  }

  String get _verificationStatus {
  final status =
      _verification['status']
          ?.toString()
          .trim();

  if (
    status == null ||
    status.isEmpty
  ) {
    return 'not_started';
  }

  return status;
}

bool get _verificationRequired =>
    _shop?['verificationRequired'] !=
    false;

Color _verificationStatusColor(
  String status,
) {
  switch (status) {
    case 'approved':
      return const Color(
        0xFF16A34A,
      );

    case 'rejected':
      return const Color(
        0xFFDC2626,
      );

    case 'needs_changes':
      return const Color(
        0xFFF59E0B,
      );

    case 'submitted':
      return const Color(
        0xFF2563EB,
      );

    case 'draft':
      return const Color(
        0xFF7C3AED,
      );

    default:
      return const Color(
        0xFF64748B,
      );
  }
}

IconData _verificationStatusIcon(
  String status,
) {
  switch (status) {
    case 'approved':
      return Icons.verified_user_rounded;

    case 'rejected':
      return Icons.cancel_rounded;

    case 'needs_changes':
      return Icons.edit_note_rounded;

    case 'submitted':
      return Icons.hourglass_top_rounded;

    case 'draft':
      return Icons.description_outlined;

    default:
      return Icons.badge_outlined;
  }
}

String _verificationStatusLabel(
  String status,
) {
  switch (status) {
    case 'approved':
      return _t(
        'Identity verified',
        'تم التحقق من الهوية',
      );

    case 'rejected':
      return _t(
        'Verification rejected',
        'تم رفض التحقق',
      );

    case 'needs_changes':
      return _t(
        'Changes required',
        'مطلوب تعديلات',
      );

    case 'submitted':
      return _t(
        'Under admin review',
        'قيد مراجعة الإدارة',
      );

    case 'draft':
      return _t(
        'Verification incomplete',
        'طلب التحقق غير مكتمل',
      );

    default:
      return _t(
        'Complete vendor verification',
        'أكملي التحقق من بيانات البائع',
      );
  }
}

String _verificationStatusDescription(
  String status,
) {
  switch (status) {
    case 'approved':
      return _t(
        'Your identity and business documents have been approved. Your shop can now receive final admin approval.',
        'تم اعتماد الهوية ووثائق المتجر. يمكن الآن للإدارة اعتماد المتجر نهائيًا.',
      );

    case 'rejected':
      return _t(
        'The verification application was rejected. Review the admin notes and submit corrected information.',
        'تم رفض طلب التحقق. راجعي ملاحظات الإدارة وأرسلي المعلومات المصححة.',
      );

    case 'needs_changes':
      return _t(
        'The admin requested changes to your documents or information.',
        'طلبت الإدارة تعديل بعض الوثائق أو المعلومات.',
      );

    case 'submitted':
      return _t(
        'Your documents were submitted and are currently being reviewed by the admin.',
        'تم إرسال وثائقك وهي الآن قيد مراجعة الإدارة.',
      );

    case 'draft':
      return _t(
        'Some verification information has been saved, but the application has not been submitted yet.',
        'تم حفظ بعض معلومات التحقق، لكن لم يتم إرسال الطلب بعد.',
      );

    default:
      return _t(
        'Upload your identity, business license, and verify the shop phone before admin approval.',
        'ارفعي الهوية ورخصة المتجر وأكدي رقم الهاتف قبل موافقة الإدارة.',
      );
  }
}

  @override
  Widget build(
    BuildContext context,
  ) {
    final palette =
        context.palette;

    const accent =
        Color(0xFF0D9488);

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        color: accent,
        child: ListView(
          padding:
              const EdgeInsets.fromLTRB(
            20,
            14,
            20,
            24,
          ),
          children: [
           Row(
  children: [
    Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: palette.borderLight,
        ),
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        tooltip: _t(
          'Menu',
          'القائمة',
        ),
       onPressed: () {
  openVendorMenu(
    isArabic: _isArabic,
  );
},
        icon: const Icon(
          Icons.menu_rounded,
          color: accent,
          size: 24,
        ),
      ),
    ),

    const SizedBox(width: 10),

    const Spacer(),

    const SizedBox(width: 8),

    const AppTopControls(
      compact: true,
    ),
  ],
),

            const SizedBox(
              height: 16,
            ),

            if (_loading)
              const Padding(
                padding:
                    EdgeInsets.all(40),
                child: Center(
                  child:
                      CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              Text(
                _error!,
                style: TextStyle(
                  color:
                      palette.textSecondary,
                ),
              )
            else ...[
              Container(
                padding:
                    const EdgeInsets.all(
                  20,
                ),
                decoration:
                    AppSurface.accentCard(
                  context,
                  accent,
                  radius: 24,
                ),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration:
                              BoxDecoration(
                            color: accent
                                .withValues(
                              alpha: 0.15,
                            ),
                            borderRadius:
                                BorderRadius
                                    .circular(
                              18,
                            ),
                          ),
                          child: const Icon(
                            Icons
                                .storefront_rounded,
                            color: accent,
                            size: 28,
                          ),
                        ),

                        const SizedBox(
                          width: 14,
                        ),

                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment
                                    .start,
                            children: [
                              Text(
                                (
                                  _shop?[
                                              'nameEn'] ??
                                          _t(
                                            'My shop',
                                            'محلي',
                                          )
                                ).toString(),
                                style:
                                    TextStyle(
                                  color: palette
                                      .textPrimary,
                                  fontSize: 18,
                                  fontWeight:
                                      FontWeight
                                          .w800,
                                ),
                              ),

                              const SizedBox(
                                height: 4,
                              ),

                              Text(
                                vendorShopTypeLabel(
                                  (
                                    _shop?[
                                                'shopType'] ??
                                            'other'
                                  ).toString(),
                                  _isArabic,
                                ),
                                style:
                                    TextStyle(
                                  color: palette
                                      .textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    Container(
                      padding:
                          const EdgeInsets
                              .symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration:
                          BoxDecoration(
                        color: _statusColor(
                          (
                            _shop?['status'] ??
                                'pending'
                          ).toString(),
                        ).withValues(
                          alpha: 0.12,
                        ),
                        borderRadius:
                            BorderRadius
                                .circular(
                          999,
                        ),
                      ),
                      child: Text(
                        vendorStatusLabel(
                          (
                            _shop?['status'] ??
                                'pending'
                          ).toString(),
                          _isArabic,
                        ),
                        style: TextStyle(
                          color: _statusColor(
                            (
                              _shop?[
                                          'status'] ??
                                      'pending'
                            ).toString(),
                          ),
                          fontWeight:
                              FontWeight.w700,
                        ),
                      ),
                    ),

                    if (
                      (
                        _shop?[
                                    'rejectionReason'] ??
                                ''
                      ).toString().isNotEmpty
                    )
                      Padding(
                        padding:
                            const EdgeInsets
                                .only(
                          top: 12,
                        ),
                        child: Text(
                          '${_t('Reason', 'السبب')}: '
                          '${_shop!['rejectionReason']}',
                          style: TextStyle(
                            color: palette
                                .textSecondary,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ),

                    if (
                      _shop?[
                              'hasPendingReview'] ==
                          true
                    )
                      Padding(
                        padding:
                            const EdgeInsets
                                .only(
                          top: 12,
                        ),
                        child: Text(
                          _t(
                            'Location or shop name changes are waiting for admin review.',
                            'تعديلات الموقع أو الاسم بانتظار مراجعة الإدارة.',
                          ),
                          style: TextStyle(
                            color:
                                palette.textMuted,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

             const SizedBox(
  height: 14,
),

if (_verificationRequired) ...[
  _verificationCard(),

  const SizedBox(
    height: 14,
  ),
],

Text(
  _t(
    'Finance',
    'الأموال',
  ),
                style: TextStyle(
                  color:
                      palette.textPrimary,
                  fontSize: 17,
                  fontWeight:
                      FontWeight.w800,
                ),
              ),

              const SizedBox(
                height: 10,
              ),

              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.all(
                  18,
                ),
                decoration:
                    AppSurface.accentCard(
                  context,
                  accent,
                  radius: 20,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration:
                          BoxDecoration(
                        color: accent
                            .withValues(
                          alpha: 0.15,
                        ),
                        borderRadius:
                            BorderRadius
                                .circular(
                          15,
                        ),
                      ),
                      child: const Icon(
                        Icons
                            .account_balance_wallet_rounded,
                        color: accent,
                        size: 25,
                      ),
                    ),

                    const SizedBox(
                      width: 13,
                    ),

                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment
                                .start,
                        children: [
                          Text(
                            _t(
                              'Net balance',
                              'الرصيد الصافي',
                            ),
                            style:
                                TextStyle(
                              color: palette
                                  .textSecondary,
                              fontSize: 12,
                              fontWeight:
                                  FontWeight
                                      .w600,
                            ),
                          ),

                          const SizedBox(
                            height: 3,
                          ),

                          Text(
                            '${_money(_finance['netBalance'])} '
                            '${_finance['currency'] ?? 'ILS'}',
                            style:
                                TextStyle(
                              color: palette
                                  .textPrimary,
                              fontSize: 22,
                              fontWeight:
                                  FontWeight
                                      .w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(
                height: 12,
              ),

              Row(
                children: [
                  Expanded(
                    child: _statCard(
                      _t(
                        'Total received',
                        'إجمالي المقبوض',
                      ),
                      '${_money(_finance['totalReceived'])} '
                      '${_finance['currency'] ?? 'ILS'}',
                      Icons
                          .arrow_downward_rounded,
                    ),
                  ),

                  const SizedBox(
                    width: 12,
                  ),

                  Expanded(
                    child: _statCard(
                      _t(
                        'Total refunded',
                        'إجمالي المسترجع',
                      ),
                      '${_money(_finance['totalRefunded'])} '
                      '${_finance['currency'] ?? 'ILS'}',
                      Icons
                          .arrow_upward_rounded,
                    ),
                  ),
                ],
              ),


              const SizedBox(
  height: 14,
),
Row(
  children: [
    Expanded(
      child: _statCard(
        _t(
          'Admin commission '
          '(${_money(_finance['commissionPercent'])}%)',
          'عمولة الإدارة '
          '(${_money(_finance['commissionPercent'])}%)',
        ),
        '${_money(_finance['adminCommission'])} '
        '${_finance['currency'] ?? 'ILS'}',
        Icons.percent_rounded,
      ),
    ),
  ],
),

const SizedBox(
  height: 14,
),

SizedBox(
  width: double.infinity,
  child: OutlinedButton(
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 16,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          18,
        ),
      ),
    ),
    onPressed: () {
      context.push(
        '/vendor/analytics',
      );
    },
    child: Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: accent.withValues(
              alpha: 0.13,
            ),
            borderRadius:
                BorderRadius.circular(
              14,
            ),
          ),
          child: const Icon(
            Icons.analytics_rounded,
            color: accent,
            size: 25,
          ),
        ),
        const SizedBox(
          width: 13,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                _t(
                  'View Analytics',
                  'عرض التحليلات',
                ),
                style: TextStyle(
                  color:
                      palette.textPrimary,
                  fontSize: 15,
                  fontWeight:
                      FontWeight.w800,
                ),
              ),
              const SizedBox(
                height: 3,
              ),
              Text(
                _t(
                  'View orders, statuses, sales, and net earnings.',
                  'عرض الطلبات وحالاتها والمبيعات وصافي الأرباح.',
                ),
                style: TextStyle(
                  color:
                      palette.textMuted,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        Icon(
          _isArabic
              ? Icons.arrow_back_ios_new_rounded
              : Icons.arrow_forward_ios_rounded,
          color: accent,
          size: 17,
        ),
      ],
    ),
  ),
),

const SizedBox(
  height: 14,
),

Row(
  children: [
    Expanded(
      child: _statCard(
        _t(
          'Products',
          'المنتجات',
        ),
        '$_productCount',
        Icons.inventory_2_rounded,
      ),
    ),

    const SizedBox(
      width: 12,
    ),

    Expanded(
      child: _statCard(
        _t(
          'Map pin',
          'موقع الخريطة',
        ),
        _shop?['hasLocation'] == true
            ? _t(
                'Set',
                'محدد',
              )
            : _t(
                'Missing',
                'غير محدد',
              ),
        Icons.location_on_rounded,
      ),
    ),
  ],
),

const SizedBox(
  height: 18,
),

              const SizedBox(
                height: 18,
              ),

              Text(
                _t(
                  'Quick tips',
                  'نصائح سريعة',
                ),
                style: TextStyle(
                  color:
                      palette.textPrimary,
                  fontWeight:
                      FontWeight.w700,
                  fontSize: 16,
                ),
              ),

              const SizedBox(
                height: 10,
              ),

              _tipTile(
                _t(
                  'Complete your map location in My Shop.',
                  'أكمل موقع المحل على الخريطة من تبويب محلي.',
                ),
              ),

              _tipTile(
                _t(
                  'Add products with prices — visitors browse only.',
                  'أضف المنتجات مع الأسعار — الزوار يتصفحون فقط.',
                ),
              ),

              _tipTile(
                _t(
                  'Your shop appears on visitor maps after admin approval.',
                  'يظهر محلك على خريطة الزوار بعد موافقة الإدارة.',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _verificationCard() {
  final palette =
      context.palette;

  final status =
      _verificationStatus;

  final color =
      _verificationStatusColor(
    status,
  );

  final adminNotes =
      (_verification['adminNotes'] ??
              '')
          .toString()
          .trim();

  final isApproved =
      status == 'approved';

  return Container(
    width: double.infinity,
    padding:
        const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: color.withValues(
        alpha: 0.08,
      ),
      borderRadius:
          BorderRadius.circular(20),
      border: Border.all(
        color: color.withValues(
          alpha: 0.3,
        ),
      ),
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
              width: 48,
              height: 48,
              decoration:
                  BoxDecoration(
                color: color.withValues(
                  alpha: 0.14,
                ),
                borderRadius:
                    BorderRadius.circular(
                  15,
                ),
              ),
              child: Icon(
                _verificationStatusIcon(
                  status,
                ),
                color: color,
                size: 25,
              ),
            ),

            const SizedBox(
              width: 13,
            ),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                children: [
                  Text(
                    _t(
                      'Vendor verification',
                      'التحقق من بيانات البائع',
                    ),
                    style: TextStyle(
                      color: palette
                          .textSecondary,
                      fontSize: 12,
                      fontWeight:
                          FontWeight.w600,
                    ),
                  ),

                  const SizedBox(
                    height: 4,
                  ),

                  Text(
                    _verificationStatusLabel(
                      status,
                    ),
                    style: TextStyle(
                      color: color,
                      fontSize: 16,
                      fontWeight:
                          FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(
          height: 12,
        ),

        Text(
          _verificationStatusDescription(
            status,
          ),
          style: TextStyle(
            color:
                palette.textSecondary,
            fontSize: 13,
            height: 1.45,
          ),
        ),

        if (
          adminNotes.isNotEmpty
        ) ...[
          const SizedBox(
            height: 12,
          ),

          Container(
            width: double.infinity,
            padding:
                const EdgeInsets.all(
              12,
            ),
            decoration:
                BoxDecoration(
              color: palette.surface,
              borderRadius:
                  BorderRadius.circular(
                13,
              ),
              border: Border.all(
                color:
                    palette.borderLight,
              ),
            ),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
              children: [
                Text(
                  _t(
                    'Admin notes',
                    'ملاحظات الإدارة',
                  ),
                  style: TextStyle(
                    color: palette
                        .textPrimary,
                    fontSize: 12,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),

                const SizedBox(
                  height: 4,
                ),

                Text(
                  adminNotes,
                  style: TextStyle(
                    color: palette
                        .textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(
          height: 14,
        ),

        SizedBox(
          width: double.infinity,
          child: isApproved
              ? OutlinedButton.icon(
                  onPressed: () async {
                    await context.push(
                      '/vendor/verification',
                    );

                    if (mounted) {
                      await _load();
                    }
                  },
                  icon: const Icon(
                    Icons
                        .visibility_outlined,
                  ),
                  label: Text(
                    _t(
                      'View verification details',
                      'عرض تفاصيل التحقق',
                    ),
                  ),
                )
              : FilledButton.icon(
                  style:
                      FilledButton.styleFrom(
                    backgroundColor:
                        color,
                    foregroundColor:
                        Colors.white,
                  ),
                  onPressed: () async {
                    await context.push(
                      '/vendor/verification',
                    );

                    if (mounted) {
                      await _load();
                    }
                  },
                  icon: Icon(
                    status ==
                            'submitted'
                        ? Icons
                            .visibility_outlined
                        : Icons
                            .arrow_forward_rounded,
                  ),
                  label: Text(
                    status ==
                            'submitted'
                        ? _t(
                            'View application status',
                            'عرض حالة الطلب',
                          )
                        : status ==
                                'needs_changes'
                            ? _t(
                                'Review requested changes',
                                'مراجعة التعديلات المطلوبة',
                              )
                            : status ==
                                    'rejected'
                                ? _t(
                                    'Correct and resubmit',
                                    'التصحيح وإعادة الإرسال',
                                  )
                                : _t(
                                    'Complete verification',
                                    'إكمال التحقق',
                                  ),
                  ),
                ),
        ),
      ],
    ),
  );
}

  Widget _statCard(
    String label,
    String value,
    IconData icon,
  ) {
    final palette =
        context.palette;

    return Container(
      padding:
          const EdgeInsets.all(16),
      decoration:
          AppSurface.card(
        context,
        radius: 18,
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: palette.primary,
            size: 22,
          ),

          const SizedBox(
            height: 10,
          ),

          Text(
            value,
            style: TextStyle(
              color:
                  palette.textPrimary,
              fontSize: 20,
              fontWeight:
                  FontWeight.w800,
            ),
          ),

          Text(
            label,
            style: TextStyle(
              color:
                  palette.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tipTile(
    String text,
  ) {
    final palette =
        context.palette;

    return Padding(
      padding:
          const EdgeInsets.only(
        bottom: 8,
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Icon(
            Icons
                .check_circle_outline_rounded,
            size: 18,
            color: palette.primary,
          ),

          const SizedBox(
            width: 8,
          ),

          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color:
                    palette.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}