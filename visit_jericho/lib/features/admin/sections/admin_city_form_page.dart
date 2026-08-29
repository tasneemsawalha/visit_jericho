import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../admin_error_utils.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';

class AdminCityFormPage extends StatefulWidget {
  final String token;
  final Map<String, dynamic>? existing;

  const AdminCityFormPage({
    super.key,
    required this.token,
    this.existing,
  });

  bool get isEdit => existing != null;

  @override
  State<AdminCityFormPage> createState() => _AdminCityFormPageState();
}

class _AdminCityFormPageState extends State<AdminCityFormPage> {
  final _admin = AdminService();
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _slug;
  late final TextEditingController _titleEn;
  late final TextEditingController _titleAr;
  late final TextEditingController _country;
  late final TextEditingController _countryAr;
  late final TextEditingController _descriptionEn;
  late final TextEditingController _descriptionAr;
  late final TextEditingController _imageUrl;
  late final TextEditingController _latitude;
  late final TextEditingController _longitude;
  late final TextEditingController _zoom;

  bool _active = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final city = widget.existing ?? const <String, dynamic>{};
    _slug = TextEditingController(text: city['slug']?.toString() ?? '');
    _titleEn = TextEditingController(
      text: city['title_en']?.toString() ?? city['city']?.toString() ?? '',
    );
    _titleAr = TextEditingController(
      text: city['title_ar']?.toString() ?? city['city_ar']?.toString() ?? '',
    );
    _country = TextEditingController(
      text: city['country']?.toString() ?? 'Palestine',
    );
    _countryAr = TextEditingController(
      text: city['country_ar']?.toString() ?? 'فلسطين',
    );
    _descriptionEn = TextEditingController(
      text: city['description_en']?.toString() ?? '',
    );
    _descriptionAr = TextEditingController(
      text: city['description_ar']?.toString() ?? '',
    );
    _imageUrl = TextEditingController(text: city['image_url']?.toString() ?? '');
    _latitude = TextEditingController(
      text: '${city['center_latitude'] ?? 31.8611}',
    );
    _longitude = TextEditingController(
      text: '${city['center_longitude'] ?? 35.4618}',
    );
    _zoom = TextEditingController(text: '${city['default_zoom'] ?? 14}');
    _active = city['is_active'] != false;
  }

  @override
  void dispose() {
    _slug.dispose();
    _titleEn.dispose();
    _titleAr.dispose();
    _country.dispose();
    _countryAr.dispose();
    _descriptionEn.dispose();
    _descriptionAr.dispose();
    _imageUrl.dispose();
    _latitude.dispose();
    _longitude.dispose();
    _zoom.dispose();
    super.dispose();
  }

  String _normalizeSlug(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final latitude = double.tryParse(_latitude.text.trim());
    final longitude = double.tryParse(_longitude.text.trim());
    final zoom = double.tryParse(_zoom.text.trim());

    if (latitude == null || longitude == null || zoom == null) {
      setState(() => _error = 'Latitude, longitude, and zoom must be valid numbers.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final payload = <String, dynamic>{
      if (!widget.isEdit) 'slug': _normalizeSlug(_slug.text),
      'city': _titleEn.text.trim(),
      'city_ar': _titleAr.text.trim(),
      'title_en': _titleEn.text.trim(),
      'title_ar': _titleAr.text.trim(),
      'country': _country.text.trim(),
      'country_ar': _countryAr.text.trim(),
      'description_en': _descriptionEn.text.trim().isEmpty
          ? null
          : _descriptionEn.text.trim(),
      'description_ar': _descriptionAr.text.trim().isEmpty
          ? null
          : _descriptionAr.text.trim(),
      'image_url': _imageUrl.text.trim().isEmpty ? null : _imageUrl.text.trim(),
      'center_latitude': latitude,
      'center_longitude': longitude,
      'default_zoom': zoom,
      'is_active': _active,
    };

    final response = widget.isEdit
        ? await _admin.updateDestination(
            widget.token,
            widget.existing!['slug'].toString(),
            payload,
          )
        : await _admin.createDestination(widget.token, payload);

    if (!mounted) return;
    if (response.statusCode == 200 || response.statusCode == 201) {
      Navigator.pop(context, true);
      return;
    }

    setState(() {
      _saving = false;
      _error = adminResponseError(
        response.data,
        fallback: widget.isEdit ? 'City update failed' : 'City creation failed',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return AdminFormScaffold(
      title: widget.isEdit ? 'Edit city' : 'Add city',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) AdminErrorBanner(message: _error!),
            if (!widget.isEdit) ...[
              TextFormField(
                controller: _slug,
                style: AdminTheme.fieldTextStyle,
                decoration: AdminTheme.fieldDecoration(
                  'Slug',
                  hint: 'nablus',
                ),
                onChanged: (value) {
                  final normalized = _normalizeSlug(value);
                  if (normalized != value && normalized.isNotEmpty) {
                    _slug.value = TextEditingValue(
                      text: normalized,
                      selection: TextSelection.collapsed(offset: normalized.length),
                    );
                  }
                },
                validator: (value) => value == null || _normalizeSlug(value).isEmpty
                    ? 'Slug is required'
                    : null,
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _titleEn,
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('City name (EN)'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'English name is required'
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _titleAr,
                    textDirection: TextDirection.rtl,
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('City name (AR)'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Arabic name is required'
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _country,
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('Country (EN)'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _countryAr,
                    textDirection: TextDirection.rtl,
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('Country (AR)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionEn,
              maxLines: 3,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Description (EN)'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionAr,
              textDirection: TextDirection.rtl,
              maxLines: 3,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Description (AR)'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _imageUrl,
              keyboardType: TextInputType.url,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Image URL'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _latitude,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('Latitude'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _longitude,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('Longitude'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _zoom,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('Map zoom'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AdminActiveSwitch(
              value: _active,
              onChanged: (value) => setState(() => _active = value),
            ),
            const SizedBox(height: 20),
            AdminPrimaryButton(
              label: widget.isEdit ? 'Save changes' : 'Add city',
              onPressed: _save,
              loading: _saving,
            ),
          ],
        ),
      ),
    );
  }
}
