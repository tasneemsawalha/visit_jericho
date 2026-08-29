import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../../../shared/vendor_constants.dart';
import '../admin_theme.dart';
import '../widgets/admin_vendor_shop_detail_sheet.dart';
import '../widgets/admin_widgets.dart';

class AdminVendorShopsSection extends StatefulWidget {
  final String token;
  final String destinationSlug;

  const AdminVendorShopsSection({super.key, required this.token, required this.destinationSlug});

  @override
  State<AdminVendorShopsSection> createState() =>
      _AdminVendorShopsSectionState();
}

class _AdminVendorShopsSectionState extends State<AdminVendorShopsSection> {
  final _admin = AdminService();
  List<Map<String, dynamic>> _items = [];
  String _filter = 'pending';
  bool _loading = true;
  String? _error;

  static const _filters = <String, String>{
    'all': 'All',
    'pending': 'Pending',
    'approved': 'Approved',
    'rejected': 'Rejected',
    'suspended': 'Suspended',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminVendorShopsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destinationSlug != widget.destinationSlug) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final status = _filter == 'all' ? null : _filter;
    final resp = await _admin.listVendorShops(widget.token, status: status, destinationSlug: widget.destinationSlug);
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      setState(() {
        _items = (resp.data['shops'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });
    } else {
      setState(() {
        _error = (resp.data is Map ? resp.data['error'] : null)?.toString() ??
            'Load failed';
        _loading = false;
      });
    }
  }

  Future<void> _openDetails(Map<String, dynamic> item) async {
    await showAdminVendorShopDetail(
      context,
      token: widget.token,
      summary: item,
      onChanged: _load,
    );
    if (mounted) _load();
  }

 Future<void> _approve(
  Map<String, dynamic> item,
) async {
  final id = item['id']?.toString() ?? '';

  final verificationRequired =
      item['verificationRequired'] != false;

  final rawVerificationStatus =
      item['verificationStatus']
          ?.toString()
          .trim();

  final verificationStatus =
      rawVerificationStatus != null &&
              rawVerificationStatus.isNotEmpty
          ? rawVerificationStatus
          : verificationRequired
              ? 'not_started'
              : 'not_required';

  final canApprove =
      !verificationRequired ||
      verificationStatus == 'approved';

  if (!canApprove) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Vendor documents must be approved before approving the shop.',
        ),
        backgroundColor: AdminTheme.warning,
      ),
    );

    await _openDetails(item);
    return;
  }

  try {
    final response =
        await _admin.approveVendorShop(
      widget.token,
      id,
    );

    if (!mounted) return;

    if (response.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Shop approved successfully',
          ),
          backgroundColor: AdminTheme.success,
        ),
      );

      await _load();
      return;
    }

    final error =
        response.data is Map
            ? response.data['error']
                ?.toString()
            : null;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? 'Could not approve shop',
        ),
        backgroundColor: AdminTheme.danger,
      ),
    );
  } catch (error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error.toString()),
        backgroundColor: AdminTheme.danger,
      ),
    );
  }
}

  Future<void> _reject(String id) async {
    final reason = await _promptReason();
    if (reason == null || reason.trim().isEmpty) return;
    await _admin.rejectVendorShop(widget.token, id, reason.trim());
    _load();
  }

  Future<void> _suspend(String id, bool suspended) async {
    await _admin.suspendVendorShop(widget.token, id, suspended: suspended);
    _load();
  }

  Future<void> _delete(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete shop?'),
        content: const Text(
          'This removes the shop and all its products permanently.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _admin.deleteVendorShop(widget.token, id);
    _load();
  }

  Future<String?> _promptReason() async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rejection reason'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Explain what the vendor should fix',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffoldBody(
      title: 'Vendor shops',
      subtitle:
          'Review new shops, then browse approved listings with photos and products.',
      action: _filterBar(),
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AdminTheme.accent),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_error != null) AdminErrorBanner(message: _error!),
                if (!_loading)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      '${_items.length} shop${_items.length == 1 ? '' : 's'} · ${_filters[_filter] ?? _filter}',
                      style: const TextStyle(
                        color: AdminTheme.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    color: AdminTheme.accent,
                    child: _items.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 80),
                              Center(
                                child: Text(
                                  'No shops in this filter',
                                  style: TextStyle(color: AdminTheme.textMuted),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: _items.length,
                            itemBuilder: (_, i) => _shopCard(_items[i]),
                          ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _filterBar() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _filters.entries
            .map(
              (e) => AdminFilterChip(
                label: e.value,
                selected: _filter == e.key,
                onTap: () {
                  if (_filter == e.key) return;
                  setState(() => _filter = e.key);
                  _load();
                },
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _shopCard(Map<String, dynamic> item) {
    final status = item['status']?.toString() ?? 'pending';
    final pendingReview = item['hasPendingReview'] == true;
    final id = item['id'].toString();

    final verificationRequired =
    item['verificationRequired'] != false;

final rawVerificationStatus =
    item['verificationStatus']
        ?.toString()
        .trim();

final verificationStatus =
    rawVerificationStatus != null &&
            rawVerificationStatus.isNotEmpty
        ? rawVerificationStatus
        : verificationRequired
            ? 'not_started'
            : 'not_required';

final canApprove =
    !verificationRequired ||
    verificationStatus == 'approved';
    final shopType = item['shopType']?.toString() ?? 'other';
    final cover = item['coverImageUrl']?.toString() ?? '';
    final email = item['ownerEmail']?.toString() ?? '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openDetails(item),
          child: AdminTheme.glassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _shopThumb(cover, shopType),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['nameEn']?.toString() ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AdminTheme.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(
                                vendorShopTypeIcon(shopType),
                                size: 14,
                                color: vendorShopTypeColor(shopType),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  vendorShopTypeLabel(shopType, false),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AdminTheme.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (email.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AdminTheme.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                        Wrap(
  spacing: 6,
  runSpacing: 6,
  children: [
    _statusBadge(
      status,
      pendingReview,
    ),

    _verificationBadge(
      verificationStatus,
    ),
  ],
),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Actions',
                      icon: const Icon(
                        Icons.more_vert_rounded,
                        color: AdminTheme.textMuted,
                      ),
                      onSelected: (value) async {
                        switch (value) {
                          case 'details':
                            await _openDetails(item);
                            break;
                          case 'approve':
  await _approve(item);
  break;
                          case 'reject':
                            await _reject(id);
                            break;
                          case 'suspend':
                            await _suspend(id, true);
                            break;
                          case 'restore':
                            await _suspend(id, false);
                            break;
                          case 'delete':
                            await _delete(id);
                            break;
                        }
                      },
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(
                          value: 'details',
                          child: Text('View details'),
                        ),
                        if (
  (status == 'pending' ||
      pendingReview) &&
  canApprove
)
  const PopupMenuItem(
    value: 'approve',
    child: Text('Approve shop'),
  ),

if (
  (status == 'pending' ||
      pendingReview) &&
  !canApprove
)
  const PopupMenuItem(
    value: 'details',
    child: Text(
      'Review verification',
    ),
  ),
                        if (status == 'pending' || pendingReview)
                          const PopupMenuItem(
                            value: 'reject',
                            child: Text('Reject'),
                          ),
                        if (status == 'approved')
                          const PopupMenuItem(
                            value: 'suspend',
                            child: Text('Suspend'),
                          ),
                        if (status == 'suspended')
                          const PopupMenuItem(
                            value: 'restore',
                            child: Text('Restore'),
                          ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete'),
                        ),
                      ],
                    ),
                  ],
                ),
                if (pendingReview)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(
                      'Pending changes awaiting review',
                      style: TextStyle(color: AdminTheme.warning, fontSize: 12),
                    ),
                  ),
                if (status == 'pending' || pendingReview) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: AdminPrimaryButton(
  label: canApprove
      ? 'Approve shop'
      : 'Verification required',
  compact: true,
  onPressed: canApprove
      ? () => _approve(item)
      : () => _openDetails(item),
),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _reject(id),
                          child: const Text('Reject'),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => _openDetails(item),
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: const Text('View details'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _shopThumb(String cover, String shopType) {
    if (cover.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: CachedNetworkImage(
          imageUrl: cover,
          width: 64,
          height: 64,
          fit: BoxFit.cover,
        ),
      );
    }
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: vendorShopTypeColor(shopType),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        vendorShopTypeIcon(shopType),
        color: Colors.white,
        size: 28,
      ),
    );
  }

  Widget _statusBadge(String status, bool pendingReview) {
    Color color;
    String label;
    switch (status) {
      case 'approved':
        color = AdminTheme.success;
        label = pendingReview ? 'Approved · changes pending' : 'Approved';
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
        label = 'Pending review';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }



  Widget _verificationBadge(
  String status,
) {
  Color color;
  String label;
  IconData icon;

  switch (status) {
    case 'approved':
      color = AdminTheme.success;
      label = 'Identity verified';
      icon = Icons.verified_user_rounded;
      break;

    case 'submitted':
      color = AdminTheme.accent;
      label = 'Documents under review';
      icon = Icons.hourglass_top_rounded;
      break;

    case 'needs_changes':
      color = AdminTheme.warning;
      label = 'Verification changes';
      icon = Icons.edit_note_rounded;
      break;

    case 'rejected':
      color = AdminTheme.danger;
      label = 'Verification rejected';
      icon = Icons.cancel_outlined;
      break;

    case 'draft':
      color = const Color(0xFF7C3AED);
      label = 'Verification draft';
      icon = Icons.description_outlined;
      break;

    case 'not_required':
      color = AdminTheme.textMuted;
      label = 'Verification not required';
      icon = Icons.remove_circle_outline;
      break;

    default:
      color = AdminTheme.warning;
      label = 'Verification not started';
      icon = Icons.badge_outlined;
  }

  return Container(
    padding: const EdgeInsets.symmetric(
      horizontal: 8,
      vertical: 4,
    ),
    decoration: BoxDecoration(
      color: color.withValues(
        alpha: 0.14,
      ),
      borderRadius:
          BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 13,
          color: color,
        ),

        const SizedBox(width: 4),

        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}
}
