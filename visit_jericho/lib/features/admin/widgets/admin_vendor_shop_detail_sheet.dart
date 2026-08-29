import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../data/admin_service.dart';
import '../../../shared/vendor_constants.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';

Future<void> showAdminVendorShopDetail(
  BuildContext context, {
  required String token,
  required Map<String, dynamic> summary,
  required VoidCallback onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AdminTheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(24),
      ),
    ),
    builder: (ctx) => _AdminVendorShopDetailSheet(
      token: token,
      summary: summary,
      onChanged: onChanged,
    ),
  );
}

class _AdminVendorShopDetailSheet
    extends StatefulWidget {
  final String token;
  final Map<String, dynamic> summary;
  final VoidCallback onChanged;

  const _AdminVendorShopDetailSheet({
    required this.token,
    required this.summary,
    required this.onChanged,
  });

  @override
  State<_AdminVendorShopDetailSheet> createState() =>
      _AdminVendorShopDetailSheetState();
}

class _AdminVendorShopDetailSheetState
    extends State<_AdminVendorShopDetailSheet> {
  final _admin = AdminService();

  Map<String, dynamic>? _shop;
  List<Map<String, dynamic>> _products = [];

  Map<String, dynamic>? _verification;
Map<String, dynamic>? _verificationOwner;

String? _verificationError;

bool _reviewingVerification = false;

  bool _loading = true;
  String? _error;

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
      _verificationError = null;
    });
  }

  final id =
      (_shop?['id'] ??
              widget.summary['id'] ??
              '')
          .toString()
          .trim();

  if (id.isEmpty) {
    if (!mounted) return;

    setState(() {
      _loading = false;
      _error = 'Shop ID is missing';
    });

    return;
  }

  try {
    final shopResp =
        await _admin.getVendorShop(
      widget.token,
      id,
    );

    if (!mounted) return;

    if (
      shopResp.statusCode != 200 ||
      shopResp.data is! Map
    ) {
      setState(() {
        _error = _responseError(
          shopResp,
          'Failed to load shop details',
        );

        _loading = false;
      });

      return;
    }

    final shopData =
        Map<String, dynamic>.from(
      shopResp.data as Map,
    );

    final loadedShop =
        shopData['shop'] is Map
            ? Map<String, dynamic>.from(
                shopData['shop'] as Map,
              )
            : Map<String, dynamic>.from(
                widget.summary,
              );

    final loadedProducts =
        (shopData['products'] as List? ??
                const [])
            .whereType<Map>()
            .map(
              (item) =>
                  Map<String, dynamic>.from(
                item,
              ),
            )
            .toList();

    Map<String, dynamic>?
        loadedVerification;

    Map<String, dynamic>?
        loadedVerificationOwner;

    String? verificationError;

    try {
      final verificationResp =
          await _admin
              .getVendorVerification(
        widget.token,
        id,
      );

      if (
        verificationResp.statusCode ==
                200 &&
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
          loadedVerification =
              Map<String, dynamic>.from(
            verificationData[
                'verification'] as Map,
          );
        }

        if (
          verificationData['owner']
              is Map
        ) {
          loadedVerificationOwner =
              Map<String, dynamic>.from(
            verificationData[
                'owner'] as Map,
          );
        }

        if (
          verificationData['shop']
              is Map
        ) {
          final verificationShop =
              Map<String, dynamic>.from(
            verificationData[
                'shop'] as Map,
          );

          loadedShop.addAll(
            verificationShop,
          );
        }
      } else {
        verificationError =
            _responseError(
          verificationResp,
          'Failed to load vendor verification',
        );
      }
    } catch (error) {
      verificationError =
          error.toString();
    }

    if (!mounted) return;

    setState(() {
      _shop = loadedShop;
      _products = loadedProducts;

      _verification =
          loadedVerification;

      _verificationOwner =
          loadedVerificationOwner;

      _verificationError =
          verificationError;

      _loading = false;
    });
  } catch (error) {
    if (!mounted) return;

    setState(() {
      _error = error.toString();
      _loading = false;
    });
  }
}

String _responseError(
  dynamic response,
  String fallback,
) {
  final data = response?.data;

  if (data is Map) {
    final message =
        data['error'] ??
        data['message'];

    if (message != null) {
      return message.toString();
    }
  }

  return fallback;
}

void _showMessage(
  String message, {
  bool error = false,
}) {
  if (!mounted) return;

  ScaffoldMessenger.of(
    context,
  ).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: error
          ? AdminTheme.danger
          : AdminTheme.success,
    ),
  );
}

bool get _verificationRequired {
  final shop =
      _shop ?? widget.summary;

  return shop[
          'verificationRequired'] !=
      false;
}

String get _verificationStatus {
  final value =
      (
        _verification?['status'] ??
        _shop?['verificationStatus'] ??
        widget.summary[
            'verificationStatus']
      )
          ?.toString()
          .trim();

  if (
    value != null &&
    value.isNotEmpty
  ) {
    return value;
  }

  return _verificationRequired
      ? 'not_started'
      : 'not_required';
}

bool get _canApproveShop =>
    !_verificationRequired ||
    _verificationStatus ==
        'approved';

 Future<void> _approve() async {
  if (!_canApproveShop) {
    _showMessage(
      'Vendor documents must be approved before approving the shop.',
      error: true,
    );

    return;
  }

  final id =
      _shop?['id']?.toString() ??
      widget.summary['id'].toString();

  try {
    final response =
        await _admin.approveVendorShop(
      widget.token,
      id,
    );

    if (!mounted) return;

    if (
      response.statusCode == 200
    ) {
      _showMessage(
        'Shop approved successfully',
      );

      widget.onChanged();
      await _load();
      return;
    }

    _showMessage(
      _responseError(
        response,
        'Could not approve the shop',
      ),
      error: true,
    );
  } catch (error) {
    _showMessage(
      error.toString(),
      error: true,
    );
  }
}

Future<String?>
    _promptVerificationNotes({
  required String title,
  required String actionLabel,
}) async {
  final controller =
      TextEditingController();

  final result =
      await showDialog<String>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(title),

        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          decoration:
              const InputDecoration(
            hintText:
                'Explain what the vendor should correct',
          ),
        ),

        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(
              dialogContext,
            ),
            child: const Text(
              'Cancel',
            ),
          ),

          FilledButton(
            onPressed: () {
              final value =
                  controller.text.trim();

              if (value.isEmpty) {
                ScaffoldMessenger.of(
                  dialogContext,
                ).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Admin notes are required',
                    ),
                  ),
                );

                return;
              }

              Navigator.pop(
                dialogContext,
                value,
              );
            },
            child: Text(
              actionLabel,
            ),
          ),
        ],
      );
    },
  );

  controller.dispose();

  return result;
}

Future<void>
    _reviewVendorVerification(
  String status,
) async {
  if (_reviewingVerification) {
    return;
  }

  String? notes;

  if (status == 'needs_changes') {
    notes =
        await _promptVerificationNotes(
      title: 'Request changes',
      actionLabel: 'Send request',
    );

    if (
      notes == null ||
      notes.trim().isEmpty
    ) {
      return;
    }
  }

  if (status == 'rejected') {
    notes =
        await _promptVerificationNotes(
      title:
          'Reject vendor verification',
      actionLabel: 'Reject',
    );

    if (
      notes == null ||
      notes.trim().isEmpty
    ) {
      return;
    }
  }

  final shopId =
      (_shop?['id'] ??
              widget.summary['id'])
          .toString();

  setState(() {
    _reviewingVerification = true;
  });

  try {
    final response =
        await _admin
            .reviewVendorVerification(
      widget.token,
      shopId,
      status: status,
      notes: notes,
    );

    if (!mounted) return;

    if (
      response.statusCode == 200
    ) {
      final message =
          status == 'approved'
              ? 'Vendor documents approved'
              : status ==
                      'needs_changes'
                  ? 'Changes requested from vendor'
                  : 'Vendor verification rejected';

      _showMessage(message);

      widget.onChanged();
      await _load();
      return;
    }

    _showMessage(
      _responseError(
        response,
        'Could not review vendor verification',
      ),
      error: true,
    );
  } catch (error) {
    _showMessage(
      error.toString(),
      error: true,
    );
  } finally {
    if (mounted) {
      setState(() {
        _reviewingVerification =
            false;
      });
    }
  }
}

Future<void> _openDocument(
  String url,
) async {
  final uri = Uri.tryParse(
    url.trim(),
  );

  if (
    uri == null ||
    !uri.hasScheme
  ) {
    _showMessage(
      'Invalid document link',
      error: true,
    );

    return;
  }

  try {
    final opened =
        await launchUrl(
      uri,
      mode:
          LaunchMode.externalApplication,
    );

    if (!opened) {
      _showMessage(
        'Could not open the document. Refresh the details and try again.',
        error: true,
      );
    }
  } catch (_) {
    _showMessage(
      'Could not open the document. The temporary link may have expired.',
      error: true,
    );
  }
}

  Future<void> _reject() async {
    final reason = await _promptReason();

    if (
      reason == null ||
      reason.trim().isEmpty
    ) {
      return;
    }

    final id =
        _shop?['id']?.toString() ??
        widget.summary['id'].toString();

    await _admin.rejectVendorShop(
      widget.token,
      id,
      reason.trim(),
    );

    widget.onChanged();
    await _load();
  }

  Future<void> _suspend(
    bool suspended,
  ) async {
    final id =
        _shop?['id']?.toString() ??
        widget.summary['id'].toString();

    await _admin.suspendVendorShop(
      widget.token,
      id,
      suspended: suspended,
    );

    widget.onChanged();
    await _load();
  }

  Future<String?> _promptReason() async {
    final controller =
        TextEditingController();

    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title:
            const Text('Rejection reason'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration:
              const InputDecoration(
            hintText:
                'Explain what the vendor should fix',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(
              ctx,
              controller.text,
            ),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shop =
        _shop ?? widget.summary;

    final shopType =
        shop['shopType']?.toString() ??
        'other';

    final status =
        shop['status']?.toString() ??
        'pending';

    final pendingReview =
        shop['hasPendingReview'] == true;

    final cover =
        shop['coverImageUrl']
                ?.toString() ??
            '';



            final acceptsOnlineOrders =
    shop['acceptsOnlineOrders'] == true;

final supportsPickup =
    shop['supportsPickup'] != false;

final supportsDelivery =
    shop['supportsDelivery'] == true;

final deliveryFee =
    (shop['deliveryFee'] ?? 0).toString();

final minimumOrder =
    (shop['minimumOrder'] ?? 0).toString();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      builder: (
        context,
        scrollController,
      ) {
        return Padding(
          padding:
              const EdgeInsets.fromLTRB(
            20,
            12,
            20,
            24,
          ),
          child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 48,
                  height: 5,
                  decoration: BoxDecoration(
                    color:
                        AdminTheme.border,
                    borderRadius:
                        BorderRadius.circular(
                      999,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              if (_loading)
                const Padding(
                  padding:
                      EdgeInsets.symmetric(
                    vertical: 48,
                  ),
                  child: Center(
                    child:
                        CircularProgressIndicator(
                      color:
                          AdminTheme.accent,
                    ),
                  ),
                )
              else ...[
                if (_error != null)
                  AdminErrorBanner(
                    message: _error!,
                  ),

                if (cover.isNotEmpty)
                  ClipRRect(
                    borderRadius:
                        BorderRadius.circular(
                      16,
                    ),
                    child:
                        CachedNetworkImage(
                      imageUrl: cover,
                      height: 160,
                      width:
                          double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),

                const SizedBox(height: 14),

                Row(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration:
                          BoxDecoration(
                        color:
                            vendorShopTypeColor(
                          shopType,
                        ),
                        borderRadius:
                            BorderRadius.circular(
                          12,
                        ),
                      ),
                      child: Icon(
                        vendorShopTypeIcon(
                          shopType,
                        ),
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment
                                .start,
                        children: [
                          Text(
                            shop['nameEn']
                                    ?.toString() ??
                                '',
                            style:
                                AdminTheme
                                    .pageTitle
                                    .copyWith(
                              fontSize: 20,
                            ),
                          ),
                          if (
                            (shop['nameAr'] ??
                                    '')
                                .toString()
                                .isNotEmpty
                          )
                            Text(
                              shop['nameAr']
                                  .toString(),
                              style:
                                  const TextStyle(
                                color:
                                    AdminTheme
                                        .textMuted,
                                fontSize: 13,
                              ),
                            ),
                          const SizedBox(
                            height: 6,
                          ),
                          Text(
                            vendorShopTypeLabel(
                              shopType,
                              false,
                            ),
                            style:
                                const TextStyle(
                              color:
                                  AdminTheme
                                      .textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _statusChip(
                      status,
                      pendingReview,
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                _infoRow(
                  'Owner',
                  shop['ownerName']
                          ?.toString() ??
                      '—',
                ),

                _infoRow(
                  'Email',
                  shop['ownerEmail']
                          ?.toString() ??
                      '—',
                ),

                if (
                  (shop['ownerPhone'] ??
                          '')
                      .toString()
                      .isNotEmpty
                )
                  _infoRow(
                    'Owner phone',
                    shop['ownerPhone']
                        .toString(),
                  ),

                if (
                  (shop['phone'] ?? '')
                      .toString()
                      .isNotEmpty
                )
                  _infoRow(
                    'Shop phone',
                    shop['phone']
                        .toString(),
                  ),

                if (
                  (shop['websiteUrl'] ??
                          '')
                      .toString()
                      .isNotEmpty
                )
                  _infoRow(
                    'Website',
                    shop['websiteUrl']
                        .toString(),
                  ),

                if (
                  shop['hasLocation'] ==
                      true
                )
                  _infoRow(
                    'Location',
                    '${shop['latitude']}, '
                        '${shop['longitude']}',
                  ),

                if (
                  (shop['openingHours'] ??
                          '')
                      .toString()
                      .isNotEmpty
                )
                  _infoRow(
                    'Hours',
                    shop['openingHours']
                        .toString(),
                  ),

                  const SizedBox(height: 12),

AdminTheme.glassPanel(
  child: Column(
    crossAxisAlignment:
        CrossAxisAlignment.start,
    children: [
      const Row(
        children: [
          Icon(
            Icons.shopping_bag_rounded,
            color: AdminTheme.accent,
            size: 20,
          ),
          SizedBox(width: 8),
          Text(
            'Ordering settings',
            style: TextStyle(
              color:
                  AdminTheme.textPrimary,
              fontSize: 15,
              fontWeight:
                  FontWeight.w800,
            ),
          ),
        ],
      ),

      const SizedBox(height: 12),

      _infoRow(
        'Online ordering',
        acceptsOnlineOrders
            ? 'Enabled'
            : 'Disabled',
      ),

      if (acceptsOnlineOrders) ...[
        _infoRow(
          'Pickup',
          supportsPickup
              ? 'Enabled'
              : 'Disabled',
        ),

        _infoRow(
          'Delivery',
          supportsDelivery
              ? 'Enabled'
              : 'Disabled',
        ),

        if (supportsDelivery)
          _infoRow(
            'Delivery fee',
            '$deliveryFee ILS',
          ),

        _infoRow(
          'Minimum order',
          '$minimumOrder ILS',
        ),
      ],
    ],
  ),
),

                if (
                  (shop['descriptionEn'] ??
                          '')
                      .toString()
                      .isNotEmpty
                ) ...[
                  const SizedBox(
                    height: 12,
                  ),
                  const Text(
                    'Description',
                    style: TextStyle(
                      color:
                          AdminTheme
                              .textPrimary,
                      fontWeight:
                          FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    shop['descriptionEn']
                        .toString(),
                    style:
                        const TextStyle(
                      color:
                          AdminTheme
                              .textMuted,
                      height: 1.45,
                    ),
                  ),
                ],

                if (
                  pendingReview &&
                  shop['pendingChanges']
                      is Map
                ) ...[
                  const SizedBox(
                    height: 12,
                  ),
                  AdminTheme.glassPanel(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment
                              .start,
                      children: [
                        const Text(
                          'Pending changes',
                          style:
                              TextStyle(
                            color:
                                AdminTheme
                                    .warning,
                            fontWeight:
                                FontWeight
                                    .w700,
                          ),
                        ),
                        const SizedBox(
                          height: 6,
                        ),
                        Text(
                          shop['pendingChanges']
                              .toString(),
                          style:
                              const TextStyle(
                            color:
                                AdminTheme
                                    .textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                if (
                  (shop['rejectionReason'] ??
                          '')
                      .toString()
                      .isNotEmpty
                ) ...[
                  const SizedBox(
                    height: 12,
                  ),
                  Text(
                    'Rejection reason: '
                    '${shop['rejectionReason']}',
                    style:
                        const TextStyle(
                      color:
                          AdminTheme.danger,
                      fontSize: 12,
                    ),
                  ),
                ],

                if (
  _verificationRequired ||
  _verification != null ||
  _verificationError != null
) ...[
  const SizedBox(height: 14),

  _vendorVerificationPanel(
    shop,
  ),
],

                const SizedBox(height: 18),

                const Text(
                  'Products',
                  style: TextStyle(
                    color:
                        AdminTheme
                            .textPrimary,
                    fontSize: 16,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 8),

                if (_products.isEmpty)
                  const Text(
                    'No products listed yet.',
                    style: TextStyle(
                      color:
                          AdminTheme
                              .textMuted,
                    ),
                  )
                else
                  ..._products.map(
                    _productTile,
                  ),

                const SizedBox(height: 16),

                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (
                      status ==
                              'pending' ||
                          pendingReview
                    )
                      AdminPrimaryButton(
  label: _canApproveShop
      ? 'Approve shop'
      : 'Verification required',
  onPressed:
      _canApproveShop
          ? _approve
          : null,
),

                    if (
                      status ==
                              'pending' ||
                          pendingReview
                    )
                      OutlinedButton(
                        onPressed: _reject,
                        child:
                            const Text(
                          'Reject',
                        ),
                      ),

                    if (
                      status ==
                      'approved'
                    )
                      OutlinedButton(
                        onPressed: () =>
                            _suspend(true),
                        child:
                            const Text(
                          'Suspend',
                        ),
                      ),

                    if (
                      status ==
                      'suspended'
                    )
                      OutlinedButton(
                        onPressed: () =>
                            _suspend(
                          false,
                        ),
                        child:
                            const Text(
                          'Restore',
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Color _verificationColor(
  String status,
) {
  switch (status) {
    case 'approved':
      return AdminTheme.success;

    case 'rejected':
      return AdminTheme.danger;

    case 'needs_changes':
      return AdminTheme.warning;

    case 'submitted':
      return AdminTheme.accent;

    case 'draft':
      return const Color(
        0xFF7C3AED,
      );

    case 'not_required':
      return AdminTheme.textMuted;

    default:
      return AdminTheme.textMuted;
  }
}

String _verificationLabel(
  String status,
) {
  switch (status) {
    case 'approved':
      return 'Verified';

    case 'rejected':
      return 'Rejected';

    case 'needs_changes':
      return 'Changes required';

    case 'submitted':
      return 'Under review';

    case 'draft':
      return 'Draft';

    case 'not_required':
      return 'Not required';

    default:
      return 'Not started';
  }
}

Widget _verificationStatusChip(
  String status,
) {
  final color =
      _verificationColor(status);

  return Container(
    padding:
        const EdgeInsets.symmetric(
      horizontal: 10,
      vertical: 6,
    ),
    decoration: BoxDecoration(
      color: color.withValues(
        alpha: 0.14,
      ),
      borderRadius:
          BorderRadius.circular(999),
    ),
    child: Text(
      _verificationLabel(status),
      style: TextStyle(
        color: color,
        fontSize: 11,
        fontWeight:
            FontWeight.w800,
      ),
    ),
  );
}
Widget _vendorVerificationPanel(
  Map<String, dynamic> shop,
) {
  final verification =
      _verification;

  final status =
      _verificationStatus;

  final color =
      _verificationColor(status);

  final identityUrl =
      (
        verification?[
                'identityDocumentUrl'] ??
            ''
      )
          .toString()
          .trim();

  final licenseUrl =
      (
        verification?[
                'businessLicenseUrl'] ??
            ''
      )
          .toString()
          .trim();

  final nationalIdLast4 =
      (
        verification?[
                'nationalIdLast4'] ??
            ''
      )
          .toString()
          .trim();

  final licenseNumber =
      (
        verification?[
                'businessLicenseNumber'] ??
            ''
      )
          .toString()
          .trim();

  final verifiedPhone =
      (
        verification?[
                'verifiedPhone'] ??
            ''
      )
          .toString()
          .trim();

  final submittedAt =
      (
        verification?[
                'submittedAt'] ??
            ''
      )
          .toString()
          .trim();

  final reviewedAt =
      (
        verification?[
                'reviewedAt'] ??
            ''
      )
          .toString()
          .trim();

  final adminNotes =
      (
        verification?[
                'adminNotes'] ??
            ''
      )
          .toString()
          .trim();

  final ownerName =
      (
        _verificationOwner?[
                'fullName'] ??
            shop['ownerName'] ??
            ''
      )
          .toString()
          .trim();

  final hasLocation =
      shop['hasLocation'] == true ||
      (
        shop['latitude'] != null &&
        shop['longitude'] != null
      );

  final hasStorefrontPhoto =
      shop['hasStorefrontPhoto'] ==
          true ||
      (
        shop['coverImageUrl'] ??
        ''
      )
          .toString()
          .trim()
          .isNotEmpty;

  return AdminTheme.glassPanel(
    tint: color,
    child: Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration:
                  BoxDecoration(
                color: color.withValues(
                  alpha: 0.14,
                ),
                borderRadius:
                    BorderRadius.circular(
                  13,
                ),
              ),
              child: Icon(
                status == 'approved'
                    ? Icons
                        .verified_user_rounded
                    : Icons
                        .badge_outlined,
                color: color,
              ),
            ),

            const SizedBox(width: 11),

            const Expanded(
              child: Text(
                'Vendor verification',
                style: TextStyle(
                  color:
                      AdminTheme
                          .textPrimary,
                  fontSize: 16,
                  fontWeight:
                      FontWeight.w800,
                ),
              ),
            ),

            _verificationStatusChip(
              status,
            ),

            IconButton(
              tooltip:
                  'Refresh temporary links',
              onPressed:
                  _reviewingVerification
                      ? null
                      : _load,
              icon: const Icon(
                Icons.refresh_rounded,
              ),
            ),
          ],
        ),

        if (
          _verificationError != null
        ) ...[
          const SizedBox(height: 12),

          Text(
            _verificationError!,
            style: const TextStyle(
              color:
                  AdminTheme.danger,
              fontSize: 12,
            ),
          ),
        ],

        const SizedBox(height: 12),

        if (verification == null) ...[
          Text(
            _verificationRequired
                ? 'The vendor has not started the verification application.'
                : 'Verification is not required for this existing shop.',
            style: const TextStyle(
              color:
                  AdminTheme.textMuted,
              height: 1.4,
            ),
          ),
        ] else ...[
          if (ownerName.isNotEmpty)
            _infoRow(
              'Owner',
              ownerName,
            ),

          if (
            nationalIdLast4.isNotEmpty
          )
            _infoRow(
              'National ID',
              'Ending in $nationalIdLast4',
            ),

          if (
            licenseNumber.isNotEmpty
          )
            _infoRow(
              'License no.',
              licenseNumber,
            ),

          if (
            verifiedPhone.isNotEmpty
          )
            _infoRow(
              'Verified phone',
              verifiedPhone,
            ),

          if (
            submittedAt.isNotEmpty
          )
            _infoRow(
              'Submitted',
              submittedAt,
            ),

          if (
            reviewedAt.isNotEmpty
          )
            _infoRow(
              'Reviewed',
              reviewedAt,
            ),

          const SizedBox(height: 8),

          Row(
            children: [
              Icon(
                hasLocation
                    ? Icons
                        .check_circle_rounded
                    : Icons
                        .cancel_outlined,
                color: hasLocation
                    ? AdminTheme.success
                    : AdminTheme.warning,
                size: 18,
              ),

              const SizedBox(width: 7),

              Expanded(
                child: Text(
                  hasLocation
                      ? 'Shop location added'
                      : 'Shop location missing',
                  style:
                      const TextStyle(
                    color:
                        AdminTheme
                            .textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 7),

          Row(
            children: [
              Icon(
                hasStorefrontPhoto
                    ? Icons
                        .check_circle_rounded
                    : Icons
                        .cancel_outlined,
                color:
                    hasStorefrontPhoto
                        ? AdminTheme.success
                        : AdminTheme.warning,
                size: 18,
              ),

              const SizedBox(width: 7),

              Expanded(
                child: Text(
                  hasStorefrontPhoto
                      ? 'Storefront photo added'
                      : 'Storefront photo missing',
                  style:
                      const TextStyle(
                    color:
                        AdminTheme
                            .textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),

          if (
            identityUrl.isNotEmpty ||
            licenseUrl.isNotEmpty
          ) ...[
            const SizedBox(height: 14),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (
                  identityUrl.isNotEmpty
                )
                  OutlinedButton.icon(
                    onPressed: () =>
                        _openDocument(
                      identityUrl,
                    ),
                    icon: const Icon(
                      Icons
                          .badge_outlined,
                    ),
                    label: const Text(
                      'Open identity',
                    ),
                  ),

                if (
                  licenseUrl.isNotEmpty
                )
                  OutlinedButton.icon(
                    onPressed: () =>
                        _openDocument(
                      licenseUrl,
                    ),
                    icon: const Icon(
                      Icons
                          .description_outlined,
                    ),
                    label: const Text(
                      'Open license',
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 7),

            const Text(
              'Document links are private and expire after five minutes. Press refresh if a link expires.',
              style: TextStyle(
                color:
                    AdminTheme.textMuted,
                fontSize: 11,
                height: 1.35,
              ),
            ),
          ],

          if (
            adminNotes.isNotEmpty
          ) ...[
            const SizedBox(height: 12),

            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.all(
                11,
              ),
              decoration:
                  BoxDecoration(
                color:
                    AdminTheme.surface,
                borderRadius:
                    BorderRadius.circular(
                  12,
                ),
                border: Border.all(
                  color:
                      AdminTheme.border,
                ),
              ),
              child: Text(
                'Admin notes: $adminNotes',
                style:
                    const TextStyle(
                  color:
                      AdminTheme
                          .textSecondary,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
          ],

          if (
            status == 'submitted'
          ) ...[
            const SizedBox(height: 15),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AdminPrimaryButton(
                  label:
                      'Approve documents',
                  loading:
                      _reviewingVerification,
                  onPressed:
                      _reviewingVerification
                          ? null
                          : () =>
                              _reviewVendorVerification(
                            'approved',
                          ),
                ),

                OutlinedButton(
                  onPressed:
                      _reviewingVerification
                          ? null
                          : () =>
                              _reviewVendorVerification(
                            'needs_changes',
                          ),
                  child: const Text(
                    'Request changes',
                  ),
                ),

                OutlinedButton(
                  style:
                      OutlinedButton
                          .styleFrom(
                    foregroundColor:
                        AdminTheme.danger,
                  ),
                  onPressed:
                      _reviewingVerification
                          ? null
                          : () =>
                              _reviewVendorVerification(
                            'rejected',
                          ),
                  child: const Text(
                    'Reject verification',
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    ),
  );
}

  Widget _statusChip(
    String status,
    bool pendingReview,
  ) {
    Color color;
    String label;

    switch (status) {
      case 'approved':
        color = AdminTheme.success;
        label = pendingReview
            ? 'Approved · changes'
            : 'Approved';
        break;

      case 'rejected':
        color = AdminTheme.danger;
        label = 'Rejected';
        break;

      case 'suspended':
        color = AdminTheme.warning;
        label = 'Suspended';
        break;

      default:
        color = AdminTheme.accent;
        label = 'Pending';
    }

    return Container(
      padding:
          const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color:
            color.withValues(
          alpha: 0.15,
        ),
        borderRadius:
            BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight:
              FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _infoRow(
    String label,
    String value,
  ) {
    return Padding(
      padding:
          const EdgeInsets.only(
        bottom: 6,
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style:
                  const TextStyle(
                color:
                    AdminTheme
                        .textMuted,
                fontSize: 12,
                fontWeight:
                    FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style:
                  const TextStyle(
                color:
                    AdminTheme
                        .textPrimary,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _productTile(
    Map<String, dynamic> product,
  ) {
    final imageUrl =
        product['imageUrl']
                ?.toString() ??
            '';

    final available =
        product['isAvailable'] !=
        false;

    return Padding(
      padding:
          const EdgeInsets.only(
        bottom: 8,
      ),
      child:
          AdminTheme.glassPanel(
        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            if (imageUrl.isNotEmpty)
              ClipRRect(
                borderRadius:
                    BorderRadius.circular(
                  10,
                ),
                child:
                    CachedNetworkImage(
                  imageUrl: imageUrl,
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                ),
              )
            else
              Container(
                width: 56,
                height: 56,
                decoration:
                    BoxDecoration(
                  color:
                      AdminTheme.border,
                  borderRadius:
                      BorderRadius
                          .circular(
                    10,
                  ),
                ),
                child: const Icon(
                  Icons
                      .inventory_2_outlined,
                  color:
                      AdminTheme
                          .textMuted,
                ),
              ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                children: [
                  Text(
                    product['nameEn']
                            ?.toString() ??
                        '',
                    style:
                        const TextStyle(
                      color:
                          AdminTheme
                              .textPrimary,
                      fontWeight:
                          FontWeight.w700,
                    ),
                  ),
                  if (
                    (product[
                                'descriptionEn'] ??
                            '')
                        .toString()
                        .isNotEmpty
                  )
                    Padding(
                      padding:
                          const EdgeInsets
                              .only(
                        top: 2,
                      ),
                      child: Text(
                        product[
                                'descriptionEn']
                            .toString(),
                        style:
                            const TextStyle(
                          color:
                              AdminTheme
                                  .textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  if (!available)
                    const Padding(
                      padding:
                          EdgeInsets.only(
                        top: 4,
                      ),
                      child: Text(
                        'Unavailable',
                        style:
                            TextStyle(
                          color:
                              AdminTheme
                                  .warning,
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            Text(
              '${product['price']} '
              '${product['currency'] ?? 'ILS'}',
              style:
                  const TextStyle(
                color:
                    AdminTheme.accent,
                fontWeight:
                    FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}