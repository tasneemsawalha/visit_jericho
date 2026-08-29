import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../admin_error_utils.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';
import '../widgets/admin_destination_picker.dart';

class AdminServiceFormPage extends StatefulWidget {
  final String token;
  final String destinationSlug;
  final Map<String, dynamic>? existing;

  const AdminServiceFormPage({super.key, required this.token, required this.destinationSlug, this.existing});

  bool get isEdit => existing != null;

  @override
  State<AdminServiceFormPage> createState() => _AdminServiceFormPageState();
}

class _AdminServiceFormPageState extends State<AdminServiceFormPage> {
  final _admin = AdminService();
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _slug;
  late final TextEditingController _titleEn;
  late final TextEditingController _titleAr;
  late final TextEditingController _lat;
  late final TextEditingController _lng;
  late final TextEditingController _address;
  late final TextEditingController _priority;
  late String _destinationSlug;
  String _type = 'pharmacy';
  bool _active = true;
  bool _saving = false;
  String? _error;

  static const _types = [
    'hospital', 'pharmacy', 'supermarket', 'mall', 'atm', 'restaurant', 'police', 'mosque',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing ?? {};
    _destinationSlug = e['destination_slug']?.toString() ?? widget.destinationSlug;
    _slug = TextEditingController(text: e['slug']?.toString() ?? '');
    _titleEn = TextEditingController(text: e['title_en']?.toString() ?? '');
    _titleAr = TextEditingController(text: e['title_ar']?.toString() ?? '');
    _lat = TextEditingController(text: '${e['latitude'] ?? 31.87}');
    _lng = TextEditingController(text: '${e['longitude'] ?? 35.45}');
    _address = TextEditingController(text: e['address_hint']?.toString() ?? '');
    _priority = TextEditingController(text: '${e['priority'] ?? 50}');
    _type = e['service_type']?.toString() ?? 'pharmacy';
    _active = e['is_active'] != false;
  }

  @override
  void dispose() {
    _slug.dispose();
    _titleEn.dispose();
    _titleAr.dispose();
    _lat.dispose();
    _lng.dispose();
    _address.dispose();
    _priority.dispose();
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
      'service_type': _type,
      'latitude': double.tryParse(_lat.text.trim()) ?? 31.87,
      'longitude': double.tryParse(_lng.text.trim()) ?? 35.45,
      'address_hint': _address.text.trim(),
      'priority': int.tryParse(_priority.text.trim()) ?? 50,
      'is_active': _active,
    };
    final resp = widget.isEdit
        ? await _admin.updateService(widget.token, _slug.text.trim(), payload)
        : await _admin.createService(widget.token, payload);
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
      title: widget.isEdit ? 'Edit service' : 'New service',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) AdminErrorBanner(message: _error!),
            AdminDestinationPicker(
              token: widget.token,
              value: _destinationSlug,
              onChanged: (value) => setState(() => _destinationSlug = value),
              onDestinationChanged: (destination) {
                if (widget.isEdit) return;
                final latitude = destination['center_latitude'];
                final longitude = destination['center_longitude'];
                if (latitude != null) _lat.text = latitude.toString();
                if (longitude != null) _lng.text = longitude.toString();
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
            DropdownButtonFormField<String>(
              value: _type,
              dropdownColor: AdminTheme.surfaceHigh,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Service type'),
              items: _types.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: (v) => setState(() => _type = v ?? _type),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _lat,
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('Latitude'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _lng,
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('Longitude'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Address hint'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _priority,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Priority'),
            ),
            const SizedBox(height: 12),
            AdminActiveSwitch(
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            const SizedBox(height: 20),
            AdminPrimaryButton(label: 'Save service', onPressed: _save, loading: _saving),
          ],
        ),
      ),
    );
  }
}
