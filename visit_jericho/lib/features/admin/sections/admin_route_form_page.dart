import 'package:flutter/material.dart';

import '../admin_error_utils.dart';
import '../../../data/admin_service.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';
import '../widgets/admin_destination_picker.dart';

class AdminRouteFormPage extends StatefulWidget {
  final String token;
  final String destinationSlug;
  final Map<String, dynamic>? existing;

  const AdminRouteFormPage({super.key, required this.token, required this.destinationSlug, this.existing});

  bool get isEdit => existing != null;

  @override
  State<AdminRouteFormPage> createState() => _AdminRouteFormPageState();
}

class _AdminRouteFormPageState extends State<AdminRouteFormPage> {
  final _admin = AdminService();
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _id;
  late final TextEditingController _titleEn;
  late final TextEditingController _titleAr;
  late final TextEditingController _summaryEn;
  late final TextEditingController _summaryAr;
  late final TextEditingController _accent;
  late final TextEditingController _minStops;
  late final TextEditingController _maxStops;
  late String _destinationSlug;
  String _targetRole = 'visitor';
  String _tripType = 'balanced';
  String _duration = 'half_day';
  String _budget = 'medium';
  bool _active = true;
  bool _saving = false;
  bool _loading = true;
  String? _error;

  List<Map<String, dynamic>> _routeLandmarks = [];
  List<Map<String, dynamic>> _allLandmarks = [];

  @override
  void initState() {
    super.initState();
    final e = widget.existing ?? {};
    _id = TextEditingController(text: e['id']?.toString() ?? '');
    _titleEn = TextEditingController(text: e['title_en']?.toString() ?? '');
    _titleAr = TextEditingController(text: e['title_ar']?.toString() ?? '');
    _summaryEn = TextEditingController(text: e['summary_en']?.toString() ?? '');
    _summaryAr = TextEditingController(text: e['summary_ar']?.toString() ?? '');
    _accent = TextEditingController(text: e['accent_color']?.toString() ?? '#4FD1C5');
    _minStops = TextEditingController(text: '${e['min_stops'] ?? 2}');
    _maxStops = TextEditingController(text: '${e['max_stops'] ?? 5}');
    _destinationSlug = e['destination_slug']?.toString() ?? widget.destinationSlug;
    _targetRole = e['target_role']?.toString() ?? 'visitor';
    _tripType = e['trip_type']?.toString() ?? 'balanced';
    _duration = e['preferred_duration']?.toString() ?? 'half_day';
    _budget = e['preferred_budget']?.toString() ?? 'medium';
    _active = e['is_active'] != false;
    _loadDetails();
  }

  Future<void> _loadLandmarksForDestination() async {
    final lookup = await _admin.lookupLandmarks(
      widget.token,
      destinationSlug: _destinationSlug,
    );
    if (lookup.statusCode == 200 && lookup.data is Map) {
      _allLandmarks = (lookup.data['landmarks'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadDetails() async {
    await _loadLandmarksForDestination();
    if (widget.isEdit) {
      final resp = await _admin.getRoute(widget.token, _id.text.trim());
      if (resp.statusCode == 200 && resp.data is Map) {
        final data = Map<String, dynamic>.from(resp.data as Map);
        _routeLandmarks = (data['landmarks'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _id.dispose();
    _titleEn.dispose();
    _titleAr.dispose();
    _summaryEn.dispose();
    _summaryAr.dispose();
    _accent.dispose();
    _minStops.dispose();
    _maxStops.dispose();
    super.dispose();
  }

  Map<String, dynamic> _routePayload() => {
        'destination_slug': _destinationSlug,
        if (!widget.isEdit) 'id': _id.text.trim(),
        'title_en': _titleEn.text.trim(),
        'title_ar': _titleAr.text.trim(),
        'summary_en': _summaryEn.text.trim(),
        'summary_ar': _summaryAr.text.trim(),
        'accent_color': _accent.text.trim(),
        'target_role': _targetRole,
        'trip_type': _tripType,
        'min_stops': int.tryParse(_minStops.text.trim()) ?? 2,
        'max_stops': int.tryParse(_maxStops.text.trim()) ?? 5,
        'preferred_duration': _duration,
        'preferred_budget': _budget,
        'route_kind': '${_targetRole}-route',
        'is_active': _active,
      };

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    final routeResp = widget.isEdit
        ? await _admin.updateRoute(widget.token, _id.text.trim(), _routePayload())
        : await _admin.createRoute(widget.token, _routePayload());

    if (routeResp.statusCode != 200 && routeResp.statusCode != 201) {
      setState(() {
        _error = adminResponseError(routeResp.data);
        _saving = false;
      });
      return;
    }

    final routeId = _id.text.trim();
    final landmarksPayload = _routeLandmarks
        .asMap()
        .entries
        .map((e) => {
              'landmark_slug': e.value['landmark_slug'],
              'position': e.key + 1,
              'expected_duration_minutes': e.value['expected_duration_minutes'] ?? 30,
              'expected_crowd': e.value['expected_crowd'] ?? 'low',
            })
        .toList();

    final landmarksResp =
        await _admin.setRouteLandmarks(widget.token, routeId, landmarksPayload);

    if (landmarksResp.statusCode != 200) {
      if (!mounted) return;
      setState(() {
        _error = adminResponseError(
          landmarksResp.data,
          fallback: 'Route saved but landmark stops failed to update',
        );
        _saving = false;
      });
      return;
    }

    if (!mounted) return;
    Navigator.pop(context, true);
  }

  void _addLandmark() async {
    if (_allLandmarks.isEmpty) return;
    final picked = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: AdminTheme.surface,
        title: const Text('Add landmark stop', style: TextStyle(color: AdminTheme.textPrimary)),
        children: _allLandmarks
            .map(
              (lm) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, lm),
                child: Text(
                  lm['title_en']?.toString() ?? lm['slug']?.toString() ?? '',
                  style: AdminTheme.fieldTextStyle,
                ),
              ),
            )
            .toList(),
      ),
    );
    if (picked == null) return;
    setState(() {
      _routeLandmarks.add({
        'landmark_slug': picked['slug'],
        'expected_duration_minutes': 30,
        'expected_crowd': 'low',
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return AdminFormScaffold(
      title: widget.isEdit ? 'Edit route' : 'New route',
      loading: _loading,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) AdminErrorBanner(message: _error!),
            AdminDestinationPicker(
              token: widget.token,
              value: _destinationSlug,
              onChanged: (value) async {
                setState(() {
                  _destinationSlug = value;
                  _routeLandmarks = [];
                  _allLandmarks = [];
                  _loading = true;
                });
                await _loadLandmarksForDestination();
              },
            ),
            const SizedBox(height: 12),
            if (!widget.isEdit)
              TextFormField(
                controller: _id,
                style: AdminTheme.fieldTextStyle,
                decoration: AdminTheme.fieldDecoration('Route ID', hint: 'visitor_heritage'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
            if (!widget.isEdit) const SizedBox(height: 12),
            TextFormField(
              controller: _titleEn,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Title (EN)'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _titleAr,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Title (AR)'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _summaryEn,
              maxLines: 2,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Summary (EN)'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _summaryAr,
              maxLines: 2,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Summary (AR)'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _targetRole,
              dropdownColor: AdminTheme.surfaceHigh,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Target role'),
              items: const ['visitor', 'student', 'family']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                  .toList(),
              onChanged: (v) => setState(() => _targetRole = v ?? _targetRole),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _tripType,
              dropdownColor: AdminTheme.surfaceHigh,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Trip type'),
              items: const [
                'balanced', 'heritage', 'scenic', 'cultural', 'family',
                'educational', 'adventure', 'quick',
              ].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: (v) => setState(() => _tripType = v ?? _tripType),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _minStops,
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('Min stops'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _maxStops,
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('Max stops'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _accent,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Accent color', hint: '#4FD1C5'),
            ),
            const SizedBox(height: 12),
            AdminActiveSwitch(
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text(
                  'Route stops',
                  style: TextStyle(
                    color: AdminTheme.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _addLandmark,
                  icon: const Icon(Icons.add_rounded, color: AdminTheme.accent),
                  label: const Text('Add stop', style: TextStyle(color: AdminTheme.accent)),
                ),
              ],
            ),
            ..._routeLandmarks.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              final slug = item['landmark_slug']?.toString() ?? '';
              String title = slug;
              for (final lm in _allLandmarks) {
                if (lm['slug'] == slug) {
                  title = lm['title_en']?.toString() ?? slug;
                  break;
                }
              }
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: AdminTheme.glassCard(radius: 14),
                child: Row(
                  children: [
                    Text('${idx + 1}.', style: const TextStyle(color: AdminTheme.textMuted)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(title, style: AdminTheme.fieldTextStyle),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _routeLandmarks.removeAt(idx)),
                      icon: const Icon(Icons.close_rounded, color: AdminTheme.danger, size: 18),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 20),
            AdminPrimaryButton(label: 'Save route', onPressed: _save, loading: _saving),
          ],
        ),
      ),
    );
  }
}
