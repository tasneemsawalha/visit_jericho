import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../data/admin_service.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';

class AdminGuidesSection extends StatefulWidget {
  final String token;
  final String destinationSlug;

  const AdminGuidesSection({
    super.key,
    required this.token,
    required this.destinationSlug,
  });

  @override
  State<AdminGuidesSection> createState() => _AdminGuidesSectionState();
}

class _AdminGuidesSectionState extends State<AdminGuidesSection> {
  final AdminService _admin = AdminService();

  List<Map<String, dynamic>> _items = [];
  String _filter = 'pending';
  bool _loading = true;
  String? _error;
  String? _loadingPlansGuideId;

  static const Map<String, String> _filters = {
    'all': 'All',
    'pending': 'Pending',
    'approved': 'Approved',
    'rejected': 'Rejected',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminGuidesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destinationSlug != widget.destinationSlug) {
      _load();
    }
  }

  String _text(
    Map<String, dynamic> item,
    List<String> keys, {
    String fallback = '',
  }) {
    for (final key in keys) {
      final value = item[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return fallback;
  }

  String _guideId(Map<String, dynamic> item) => _text(
        item,
        const ['id', 'guideProfileId', 'guide_profile_id', 'userId', 'user_id'],
      );

  String _status(Map<String, dynamic> item) => _text(
        item,
        const ['applicationStatus', 'application_status', 'status'],
        fallback: 'pending',
      ).toLowerCase();

String _name(Map<String, dynamic> item) {
  final profile = item['profiles'];

  if (profile is Map) {
    final value =
        profile['full_name'] ??
        profile['fullName'] ??
        profile['name'];

    if (value != null && value.toString().trim().isNotEmpty) {
      return value.toString().trim();
    }
  }

  return _text(
    item,
    const [
      'fullName',
      'full_name',
      'name',
      'userName',
      'user_name',
    ],
    fallback: 'Unnamed guide',
  );
}
 String _email(Map<String, dynamic> item) {
  final profile = item['profiles'];

  if (profile is Map) {
    final value = profile['email'];

    if (value != null && value.toString().trim().isNotEmpty) {
      return value.toString().trim();
    }
  }

  return _text(
    item,
    const [
      'email',
      'userEmail',
      'user_email',
    ],
  );
}

  String _languages(Map<String, dynamic> item) {
    final value = item['languages'] ??
        item['spokenLanguages'] ??
        item['spoken_languages'];

    if (value is List) {
      return value
          .map((entry) => entry.toString().trim())
          .where((entry) => entry.isNotEmpty)
          .join(', ');
    }

    if (value != null && value.toString().trim().isNotEmpty) {
      return value.toString().trim();
    }

    return 'Not specified';
  }

  String _experience(Map<String, dynamic> item) {
   final value = item['experienceYears'] ??
    item['experience_years'] ??
    item['yearsOfExperience'] ??
    item['years_of_experience'] ??
    item['years_experience'];

    if (value == null || value.toString().trim().isEmpty) {
      return 'Not specified';
    }

    final number = num.tryParse(value.toString());
    if (number == null) return value.toString();

    return '${number.toString()} year${number == 1 ? '' : 's'}';
  }

  String _certificateUrl(Map<String, dynamic> item) => _text(
        item,
        const [
          'certificateUrl',
          'certificate_url',
          'universityCertificateUrl',
          'university_certificate_url',
        ],
      );

  String _rejectionReason(Map<String, dynamic> item) => _text(
        item,
        const ['rejectionReason', 'rejection_reason'],
      );

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final status = _filter == 'all' ? null : _filter;
      final response = await _admin.listGuides(
        widget.token,
        status: status,
        destinationSlug: widget.destinationSlug,
      );

      if (!mounted) return;

      if (response.statusCode == 200 && response.data is Map) {
        final data = Map<String, dynamic>.from(response.data as Map);
        final rawItems =
            data['guides'] ?? data['applications'] ?? data['items'] ?? const [];

        setState(() {
          _items = rawItems is List
              ? rawItems
                  .whereType<Map>()
                  .map((item) => Map<String, dynamic>.from(item))
                  .toList()
              : <Map<String, dynamic>>[];
          _loading = false;
        });
      } else {
        setState(() {
          _error = response.data is Map
              ? ((response.data as Map)['error'] ??
                      (response.data as Map)['message'] ??
                      'Could not load guide applications')
                  .toString()
              : 'Could not load guide applications';
          _loading = false;
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load guide applications: $error';
        _loading = false;
      });
    }
  }

  Future<void> _approve(String id) async {
    if (id.isEmpty) {
      _showMessage('Guide ID is missing');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Approve guide?'),
        content: const Text(
          'The application will be approved and the user role will become guide.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final response = await _admin.approveGuide(widget.token, id);
      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 204) {
        _showMessage('Guide approved successfully');
        await _load();
      } else {
        _showMessage(_responseError(response.data, 'Approval failed'));
      }
    } catch (error) {
      if (!mounted) return;
      _showMessage('Approval failed: $error');
    }
  }

  Future<void> _reject(String id) async {
    if (id.isEmpty) {
      _showMessage('Guide ID is missing');
      return;
    }

    final reason = await _promptReason();
    if (reason == null || reason.trim().isEmpty) return;

    try {
      final response = await _admin.rejectGuide(
        widget.token,
        id,
        reason.trim(),
      );

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 204) {
        _showMessage('Guide application rejected');
        await _load();
      } else {
        _showMessage(_responseError(response.data, 'Rejection failed'));
      }
    } catch (error) {
      if (!mounted) return;
      _showMessage('Rejection failed: $error');
    }
  }

  String _responseError(dynamic data, String fallback) {
    if (data is Map) {
      return (data['error'] ?? data['message'] ?? fallback).toString();
    }
    return fallback;
  }

  Future<String?> _promptReason() async {
    final controller = TextEditingController();

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rejection reason'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Explain why the application was rejected',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final reason = controller.text.trim();
              if (reason.isEmpty) return;
              Navigator.pop(dialogContext, reason);
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );

    controller.dispose();
    return result;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _showCertificate(String url) async {
    if (url.trim().isEmpty) {
      _showMessage('No certificate was uploaded');
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('University certificate'),
        content: SizedBox(
          width: 500,
          child: SelectableText(url),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (!dialogContext.mounted) return;
              ScaffoldMessenger.of(dialogContext).showSnackBar(
                const SnackBar(content: Text('Certificate link copied')),
              );
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copy link'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  String _shortTime(dynamic value) {
    final text = (value ?? '').toString();
    return text.length >= 5 ? text.substring(0, 5) : text;
  }

  String _planStatus(dynamic value) {
    final status = (value ?? 'unknown').toString().replaceAll('_', ' ');
    return status.isEmpty
        ? 'Unknown'
        : '${status[0].toUpperCase()}${status.substring(1)}';
  }

  String _personName(dynamic raw) {
    if (raw is! Map) return 'Visitor';
    final person = Map<String, dynamic>.from(raw);
    return (person['full_name'] ?? person['email'] ?? 'Visitor').toString();
  }

  String _personContact(dynamic raw) {
    if (raw is! Map) return '';
    final person = Map<String, dynamic>.from(raw);
    return (person['phone'] ?? person['email'] ?? '').toString();
  }

  Future<void> _showGuidePlans(Map<String, dynamic> item) async {
    final id = _guideId(item);
    if (id.isEmpty || _loadingPlansGuideId != null) return;

    setState(() => _loadingPlansGuideId = id);

    try {
      final response = await _admin.getGuidePlans(widget.token, id);
      if (!mounted) return;

      if (response.statusCode != 200 || response.data is! Map) {
        _showMessage(_responseError(response.data, 'Could not load guide plans'));
        return;
      }

      final data = Map<String, dynamic>.from(response.data as Map);
      final individual = data['individualBookings'] is List
          ? (data['individualBookings'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : <Map<String, dynamic>>[];
      final groups = data['groupTours'] is List
          ? (data['groupTours'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .where((tour) {
                final status = (tour['status'] ?? '')
                    .toString()
                    .toLowerCase();

                return status != 'expired' &&
                    status != 'cancelled' &&
                    status != 'completed';
              })
              .toList()
          : <Map<String, dynamic>>[];

      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AdminTheme.surface,
        builder: (sheetContext) => FractionallySizedBox(
          heightFactor: 0.92,
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _name(item),
                              style: const TextStyle(
                                color: AdminTheme.textPrimary,
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${individual.length} individual · ${groups.length} group tours',
                              style: const TextStyle(
                                color: AdminTheme.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      _plansSectionTitle(
                        'Individual tours',
                        individual.length,
                        Icons.person_rounded,
                      ),
                      const SizedBox(height: 10),
                      if (individual.isEmpty)
                        _emptyPlans('No individual bookings for this guide.')
                      else
                        ...individual.map(_individualPlanCard),
                      const SizedBox(height: 24),
                      _plansSectionTitle(
                        'Group tours',
                        groups.length,
                        Icons.groups_rounded,
                      ),
                      const SizedBox(height: 10),
                      if (groups.isEmpty)
                        _emptyPlans('No group tours for this guide.')
                      else
                        ...groups.map(_groupPlanCard),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (error) {
      if (mounted) _showMessage('Could not load guide plans: $error');
    } finally {
      if (mounted) setState(() => _loadingPlansGuideId = null);
    }
  }

  Widget _plansSectionTitle(String title, int count, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AdminTheme.accent),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AdminTheme.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: AdminTheme.accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              color: AdminTheme.accent,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyPlans(String message) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AdminTheme.surfaceHigh,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AdminTheme.border),
        ),
        child: Text(
          message,
          style: const TextStyle(color: AdminTheme.textMuted),
        ),
      );

  Widget _individualPlanCard(Map<String, dynamic> booking) {
    final visitor = booking['visitor'];
    final name = _personName(visitor);
    final contact = _personContact(visitor);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AdminTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AdminTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0x1A38BDF8),
                child: Icon(Icons.person_rounded, color: AdminTheme.accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: AdminTheme.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (contact.isNotEmpty)
                      Text(
                        contact,
                        style: const TextStyle(
                          color: AdminTheme.textMuted,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              _planStatusChip(booking['booking_status']),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            '${booking['booking_date'] ?? ''} · '
            '${_shortTime(booking['start_time'])} - '
            '${_shortTime(booking['end_time'])}',
            style: const TextStyle(color: AdminTheme.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            'Meeting: ${booking['meeting_point'] ?? 'Not specified'}',
            style: const TextStyle(color: AdminTheme.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _groupPlanCard(Map<String, dynamic> tour) {
    final members = tour['members'] is List
        ? (tour['members'] as List).whereType<Map>().toList()
        : <Map>[];
    final max = tour['max_participants'] ?? 5;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AdminTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AdminTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  (tour['title'] ?? 'Group tour').toString(),
                  style: const TextStyle(
                    color: AdminTheme.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              _planStatusChip(tour['status']),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${tour['tour_date'] ?? ''} · '
            '${_shortTime(tour['start_time'])} - '
            '${_shortTime(tour['end_time'])}',
            style: const TextStyle(color: AdminTheme.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            '${members.length} / $max registered · '
            '\$${tour['price_per_person'] ?? 0} per person',
            style: const TextStyle(color: AdminTheme.textMuted, fontSize: 12),
          ),
          if (members.isNotEmpty) ...[
            const Divider(height: 22),
            const Text(
              'Registered visitors',
              style: TextStyle(
                color: AdminTheme.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            ...members.map((raw) {
              final member = Map<String, dynamic>.from(raw);
              final visitor = member['visitor'];
              final contact = _personContact(visitor);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      size: 17,
                      color: AdminTheme.accent,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _personName(visitor),
                        style: const TextStyle(
                          color: AdminTheme.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (contact.isNotEmpty)
                      Flexible(
                        child: Text(
                          contact,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AdminTheme.textMuted,
                            fontSize: 10,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _planStatusChip(dynamic value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AdminTheme.accent.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        _planStatus(value),
        style: const TextStyle(
          color: AdminTheme.accent,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  void _showDetails(Map<String, dynamic> item) {
    final status = _status(item);
    final certificate = _certificateUrl(item);
    final rejectionReason = _rejectionReason(item);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AdminTheme.surface,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(sheetContext).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Guide application',
                        style: TextStyle(
                          color: AdminTheme.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AdminTheme.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _detailRow(Icons.person_outline_rounded, 'Name', _name(item)),
                _detailRow(Icons.email_outlined, 'Email', _email(item)),
                _detailRow(Icons.language_rounded, 'Languages', _languages(item)),
                _detailRow(
                  Icons.workspace_premium_outlined,
                  'Experience',
                  _experience(item),
                ),
                _detailRow(
                  Icons.info_outline_rounded,
                  'Status',
                  _statusLabel(status),
                ),
                if (rejectionReason.isNotEmpty)
                  _detailRow(
                    Icons.report_gmailerrorred_rounded,
                    'Rejection reason',
                    rejectionReason,
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: certificate.isEmpty
                      ? null
                      : () => _showCertificate(certificate),
                  icon: const Icon(Icons.description_outlined),
                  label: Text(
                    certificate.isEmpty
                        ? 'No certificate uploaded'
                        : 'View certificate',
                  ),
                ),
                if (status == 'pending') ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: AdminPrimaryButton(
                          label: 'Approve',
                          compact: true,
                          onPressed: () async {
                            Navigator.pop(sheetContext);
                            await _approve(_guideId(item));
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            Navigator.pop(sheetContext);
                            await _reject(_guideId(item));
                          },
                          child: const Text('Reject'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: AdminTheme.accent),
          const SizedBox(width: 10),
          SizedBox(
            width: 115,
            child: Text(
              label,
              style: const TextStyle(
                color: AdminTheme.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? 'Not specified' : value,
              style: const TextStyle(
                color: AdminTheme.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffoldBody(
      title: 'Guide applications',
      subtitle:
          'Review university certificates and approve qualified tour guides.',
      action: _filterBar(),
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AdminTheme.accent),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_error != null) AdminErrorBanner(message: _error!),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    '${_items.length} application${_items.length == 1 ? '' : 's'} · '
                    '${_filters[_filter] ?? _filter}',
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
                                  'No guide applications in this filter',
                                  style: TextStyle(
                                    color: AdminTheme.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: _items.length,
                            itemBuilder: (_, index) =>
                                _guideCard(_items[index]),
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
              (entry) => AdminFilterChip(
                label: entry.value,
                selected: _filter == entry.key,
                onTap: () {
                  if (_filter == entry.key) return;
                  setState(() => _filter = entry.key);
                  _load();
                },
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _guideCard(Map<String, dynamic> item) {
    final status = _status(item);
    final id = _guideId(item);
    final email = _email(item);
    final certificate = _certificateUrl(item);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showDetails(item),
          borderRadius: BorderRadius.circular(16),
          child: AdminTheme.glassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: AdminTheme.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AdminTheme.accent.withValues(alpha: 0.25),
                        ),
                      ),
                      child: const Icon(
                        Icons.badge_rounded,
                        color: AdminTheme.accent,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: _loadingPlansGuideId == id
                                ? null
                                : () => _showGuidePlans(item),
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _name(item),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AdminTheme.accent,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                  if (_loadingPlansGuideId == id)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 7),
                                      child: SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AdminTheme.accent,
                                        ),
                                      ),
                                    )
                                  else
                                    const Icon(
                                      Icons.open_in_new_rounded,
                                      size: 15,
                                      color: AdminTheme.accent,
                                    ),
                                ],
                              ),
                            ),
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
                          _infoLine(Icons.language_rounded, _languages(item)),
                          const SizedBox(height: 5),
                          _infoLine(
                            Icons.workspace_premium_outlined,
                            _experience(item),
                          ),
                          const SizedBox(height: 8),
                          _statusBadge(status),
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
                            _showDetails(item);
                            break;
                          case 'certificate':
                            await _showCertificate(certificate);
                            break;
                          case 'approve':
                            await _approve(id);
                            break;
                          case 'reject':
                            await _reject(id);
                            break;
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'details',
                          child: Text('View details'),
                        ),
                        PopupMenuItem(
                          value: 'certificate',
                          enabled: certificate.isNotEmpty,
                          child: const Text('View certificate'),
                        ),
                        if (status == 'pending')
                          const PopupMenuItem(
                            value: 'approve',
                            child: Text('Approve'),
                          ),
                        if (status == 'pending')
                          const PopupMenuItem(
                            value: 'reject',
                            child: Text('Reject'),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: certificate.isEmpty
                      ? null
                      : () => _showCertificate(certificate),
                  icon: const Icon(Icons.description_outlined, size: 17),
                  label: Text(
                    certificate.isEmpty ? 'No certificate' : 'View certificate',
                  ),
                ),
                if (status == 'pending') ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: AdminPrimaryButton(
                          label: 'Approve',
                          compact: true,
                          onPressed: () => _approve(id),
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
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoLine(IconData icon, String value) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AdminTheme.textMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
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
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'approved':
        return 'Approved';
      case 'rejected':
        return 'Rejected';
      default:
        return 'Pending review';
    }
  }

  Widget _statusBadge(String status) {
    late final Color color;

    switch (status) {
      case 'approved':
        color = AdminTheme.success;
        break;
      case 'rejected':
        color = AdminTheme.danger;
        break;
      default:
        color = AdminTheme.accent;
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          _statusLabel(status),
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
