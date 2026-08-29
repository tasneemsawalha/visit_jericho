import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../admin_error_utils.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';
import '../widgets/admin_destination_picker.dart';

class AdminActivityFormPage extends StatefulWidget {
  final String token;
  final String destinationSlug;
  final Map<String, dynamic>? existing;

  const AdminActivityFormPage({super.key, required this.token, required this.destinationSlug, this.existing});

  bool get isEdit => existing != null;

  @override
  State<AdminActivityFormPage> createState() => _AdminActivityFormPageState();
}

class _AdminActivityFormPageState extends State<AdminActivityFormPage> {
  final _admin = AdminService();
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _slug;
  late final TextEditingController _titleEn;
  late final TextEditingController _titleAr;
  late final TextEditingController _descEn;
  late final TextEditingController _costMin;
  late final TextEditingController _costMax;
  late final TextEditingController _duration;
  late String _destinationSlug;
  String? _landmarkId;
  String _type = 'visit';
  String _budget = 'medium';
  bool _active = true;
  bool _saving = false;
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _landmarks = [];

  @override
  void initState() {
    super.initState();
    final e = widget.existing ?? {};
    _destinationSlug = e['destination_slug']?.toString() ?? widget.destinationSlug;
    _slug = TextEditingController(text: e['slug']?.toString() ?? '');
    _titleEn = TextEditingController(text: e['title_en']?.toString() ?? '');
    _titleAr = TextEditingController(text: e['title_ar']?.toString() ?? '');
    _descEn = TextEditingController(text: e['description_en']?.toString() ?? '');
    _costMin = TextEditingController(text: '${e['cost_min'] ?? 0}');
    _costMax = TextEditingController(text: '${e['cost_max'] ?? 0}');
    _duration = TextEditingController(text: '${e['duration_minutes'] ?? 30}');
    _landmarkId = e['landmark_id']?.toString();
    _type = e['activity_type']?.toString() ?? 'visit';
    _budget = e['budget_tier']?.toString() ?? 'medium';
    _active = e['is_active'] != false;
    _loadLandmarks();
  }

  Future<void> _loadLandmarks() async {
final resp = await _admin.lookupLandmarks(
  widget.token,
  destinationSlug: _destinationSlug,
);    if (resp.statusCode == 200 && resp.data is Map) {
      _landmarks = (resp.data['landmarks'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (mounted) setState(() => _loading = false);
  }

  String? get _safeLandmarkId {
    if (_landmarkId == null) return null;
    final exists = _landmarks.any((lm) => lm['id']?.toString() == _landmarkId);
    return exists ? _landmarkId : null;
  }

  static const _activityTypes = ['visit', 'workshop', 'tour', 'meal', 'rest', 'talk'];

  String get _safeActivityType =>
      _activityTypes.contains(_type) ? _type : 'visit';

  @override
  void dispose() {
    _slug.dispose();
    _titleEn.dispose();
    _titleAr.dispose();
    _descEn.dispose();
    _costMin.dispose();
    _costMax.dispose();
    _duration.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final payload = {
      'destination_slug': _destinationSlug,
      if (!widget.isEdit) 'slug': _slug.text.trim(),
      'title_en': _titleEn.text.trim(),
      'title_ar': _titleAr.text.trim(),
      'description_en': _descEn.text.trim(),
      'landmark_id': _landmarkId,
      'activity_type': _type,
      'budget_tier': _budget,
      'cost_min': double.tryParse(_costMin.text.trim()) ?? 0,
      'cost_max': double.tryParse(_costMax.text.trim()) ?? 0,
      'duration_minutes': int.tryParse(_duration.text.trim()) ?? 30,
      'is_active': _active,
    };
    final resp = widget.isEdit
        ? await _admin.updateActivity(widget.token, _slug.text.trim(), payload)
        : await _admin.createActivity(widget.token, payload);
    if (!mounted) return;
    if (resp.statusCode == 200 || resp.statusCode == 201) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _error = adminResponseError(resp.data);
      _saving = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AdminFormScaffold(
      title: widget.isEdit ? 'Edit activity' : 'New activity',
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
                  _landmarkId = null;
                  _landmarks = [];
                  _loading = true;
                });
                await _loadLandmarks();
              },
            ),
            const SizedBox(height: 12),
            if (!widget.isEdit)
              TextFormField(
                controller: _slug,
                style: AdminTheme.fieldTextStyle,
                decoration: AdminTheme.fieldDecoration('Slug'),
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
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descEn,
              maxLines: 3,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Description (EN)'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              value: _safeLandmarkId,
              dropdownColor: AdminTheme.surfaceHigh,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Linked landmark'),
              items: [
                const DropdownMenuItem(value: null, child: Text('None')),
                ..._landmarks.map(
                  (lm) => DropdownMenuItem(
                    value: lm['id']?.toString(),
                    child: Text(lm['title_en']?.toString() ?? lm['slug']?.toString() ?? ''),
                  ),
                ),
              ],
              onChanged: (v) => setState(() => _landmarkId = v),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _costMin,
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('Cost min (\$)'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _costMax,
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('Cost max (\$)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _duration,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Duration (min)'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _safeActivityType,
              dropdownColor: AdminTheme.surfaceHigh,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Activity type'),
              items: const ['visit', 'workshop', 'tour', 'meal', 'rest', 'talk']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                  .toList(),
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: 12),
            AdminActiveSwitch(
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            const SizedBox(height: 20),
            AdminPrimaryButton(label: 'Save activity', onPressed: _save, loading: _saving),
          ],
        ),
      ),
    );
  }
}
