import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../../../shared/picked_image.dart';
import '../admin_error_utils.dart';
import '../admin_theme.dart';
import '../widgets/admin_image_field.dart';
import '../widgets/admin_destination_picker.dart';
import '../widgets/admin_widgets.dart';

class AdminLandmarkFormPage extends StatefulWidget {
  final String token;
  final String destinationSlug;
  final Map<String, dynamic>? existing;

  const AdminLandmarkFormPage({super.key, required this.token, required this.destinationSlug, this.existing});

  bool get isEdit => existing != null;

  @override
  State<AdminLandmarkFormPage> createState() => _AdminLandmarkFormPageState();
}

class _AdminLandmarkFormPageState extends State<AdminLandmarkFormPage> {
  final _admin = AdminService();
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _slug;
  late final TextEditingController _titleEn;
  late final TextEditingController _titleAr;
  late final TextEditingController _descEn;
  late final TextEditingController _descAr;
  late final TextEditingController _lat;
  late final TextEditingController _lng;
  late final TextEditingController _costMin;
  late final TextEditingController _costMax;
  late final TextEditingController _duration;
  late final TextEditingController _priority;
  late final TextEditingController _tripTypes;
  late final TextEditingController _labelEn;
  late final TextEditingController _labelAr;
  late String _destinationSlug;
  String _category = 'cultural';
  String _budgetTier = 'medium';
  String _effort = 'easy';
  bool _active = true;
  bool _saving = false;
  bool _uploading = false;
  String? _coverUrl;
  List<String> _galleryUrls = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing ?? {};
    _slug = TextEditingController(text: e['slug']?.toString() ?? '');
    _titleEn = TextEditingController(text: e['title_en']?.toString() ?? '');
    _titleAr = TextEditingController(text: e['title_ar']?.toString() ?? '');
    _descEn = TextEditingController(text: e['description_en']?.toString() ?? '');
    _descAr = TextEditingController(text: e['description_ar']?.toString() ?? '');
    _lat = TextEditingController(text: '${e['latitude'] ?? 31.87}');
    _lng = TextEditingController(text: '${e['longitude'] ?? 35.45}');
    _costMin = TextEditingController(text: '${e['entry_cost_min'] ?? 0}');
    _costMax = TextEditingController(text: '${e['entry_cost_max'] ?? 0}');
    _duration = TextEditingController(text: '${e['typical_duration_minutes'] ?? 30}');
    _priority = TextEditingController(text: '${e['priority_score'] ?? 50}');
    _tripTypes = TextEditingController(
      text: (e['trip_types'] as List?)?.join(', ') ?? 'heritage, cultural',
    );
    _labelEn = TextEditingController(text: e['label_en']?.toString() ?? '');
    _labelAr = TextEditingController(text: e['label_ar']?.toString() ?? '');
    _destinationSlug = e['destination_slug']?.toString() ?? widget.destinationSlug;
    _category = e['category']?.toString() ?? 'cultural';
    _budgetTier = e['budget_tier']?.toString() ?? 'medium';
    _effort = e['visit_effort']?.toString() ?? 'easy';
    _active = e['is_active'] != false;
    _coverUrl = e['image_url']?.toString();
    _galleryUrls = (e['gallery_urls'] as List?)
            ?.map((v) => v.toString())
            .where((v) => v.isNotEmpty)
            .toList() ??
        [];
  }

  @override
  void dispose() {
    _slug.dispose();
    _titleEn.dispose();
    _titleAr.dispose();
    _descEn.dispose();
    _descAr.dispose();
    _lat.dispose();
    _lng.dispose();
    _costMin.dispose();
    _costMax.dispose();
    _duration.dispose();
    _priority.dispose();
    _tripTypes.dispose();
    _labelEn.dispose();
    _labelAr.dispose();
    super.dispose();
  }

  Map<String, dynamic> _payload() => {
        if (!widget.isEdit) 'slug': _slug.text.trim(),
        'title_en': _titleEn.text.trim(),
        'title_ar': _titleAr.text.trim(),
        'description_en': _descEn.text.trim(),
        'description_ar': _descAr.text.trim(),
        'latitude': double.tryParse(_lat.text.trim()) ?? 31.87,
        'longitude': double.tryParse(_lng.text.trim()) ?? 35.45,
        'image_url': (_coverUrl == null || _coverUrl!.trim().isEmpty) ? null : _coverUrl,
        'gallery_urls': _galleryUrls,
        'destination_slug': _destinationSlug,
        'category': _category,
        'budget_tier': _budgetTier,
        'entry_cost_min': double.tryParse(_costMin.text.trim()) ?? 0,
        'entry_cost_max': double.tryParse(_costMax.text.trim()) ?? 0,
        'visit_effort': _effort,
        'typical_duration_minutes': int.tryParse(_duration.text.trim()) ?? 30,
        'priority_score': int.tryParse(_priority.text.trim()) ?? 50,
        'trip_types': _tripTypes.text.trim(),
        'label_en': _labelEn.text.trim(),
        'label_ar': _labelAr.text.trim(),
        'is_active': _active,
      };

  Future<String?> _uploadCover(PickedImage image) async {
    setState(() => _uploading = true);
    final resp = await _admin.uploadLandmarkImage(widget.token, image);
    if (!mounted) return null;
    setState(() => _uploading = false);
    if (resp.statusCode == 201 && resp.data is Map) {
      return (resp.data as Map)['url']?.toString();
    }
    setState(() {
      _error = adminResponseError(resp.data, fallback: 'Image upload failed');
    });
    return null;
  }

  Future<List<String>> _uploadGallery(List<PickedImage> images) async {
    setState(() => _uploading = true);
    final resp = await _admin.uploadLandmarkImages(widget.token, images);
    if (!mounted) return [];
    setState(() => _uploading = false);
    if (resp.statusCode == 201 && resp.data is Map) {
      return ((resp.data as Map)['urls'] as List? ?? [])
          .map((v) => v.toString())
          .where((v) => v.isNotEmpty)
          .toList();
    }
    setState(() {
      _error = adminResponseError(resp.data, fallback: 'Gallery upload failed');
    });
    return [];
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    final resp = widget.isEdit
        ? await _admin.updateLandmark(widget.token, _slug.text.trim(), _payload())
        : await _admin.createLandmark(widget.token, _payload());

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
      title: widget.isEdit ? 'Edit landmark' : 'New landmark',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) AdminErrorBanner(message: _error!),
            if (!widget.isEdit)
              TextFormField(
                controller: _slug,
                style: AdminTheme.fieldTextStyle,
                decoration: AdminTheme.fieldDecoration('Slug', hint: 'tell-al-sultan'),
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
              controller: _descEn,
              maxLines: 3,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Description (EN)'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descAr,
              maxLines: 3,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Description (AR)'),
            ),
            const SizedBox(height: 12),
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
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _costMin,
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('Entry cost min (\$)'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _costMax,
                    style: AdminTheme.fieldTextStyle,
                    decoration: AdminTheme.fieldDecoration('Entry cost max (\$)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _tripTypes,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration(
                'Trip types',
                hint: 'heritage, scenic, cultural',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _category,
              dropdownColor: AdminTheme.surfaceHigh,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Category'),
              items: const [
                'archaeological', 'religious', 'cultural', 'natural', 'market',
              ].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _budgetTier,
              dropdownColor: AdminTheme.surfaceHigh,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Budget tier'),
              items: const ['free', 'low', 'medium', 'high']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                  .toList(),
              onChanged: (v) => setState(() => _budgetTier = v ?? _budgetTier),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _effort,
              dropdownColor: AdminTheme.surfaceHigh,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Visit effort'),
              items: const ['low', 'easy', 'medium', 'hard']
                  .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                  .toList(),
              onChanged: (v) => setState(() => _effort = v ?? _effort),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _duration,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Typical duration (min)'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _priority,
              style: AdminTheme.fieldTextStyle,
              decoration: AdminTheme.fieldDecoration('Priority score (0-100)'),
              validator: (v) {
                final n = int.tryParse(v ?? '');
                if (n == null || n < 0 || n > 100) return 'Enter 0–100';
                return null;
              },
            ),
            const SizedBox(height: 16),
            AdminImageField(
              label: 'Cover & gallery photos',
              imageUrl: _coverUrl,
              galleryUrls: _galleryUrls,
              uploading: _uploading,
              onCoverChanged: (url) => setState(() => _coverUrl = url),
              onGalleryChanged: (urls) => setState(() => _galleryUrls = urls),
              onUploadCover: _uploadCover,
              onUploadGallery: _uploadGallery,
            ),
            const SizedBox(height: 12),
            AdminActiveSwitch(
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            const SizedBox(height: 20),
            AdminPrimaryButton(
              label: 'Save landmark',
              onPressed: (_saving || _uploading) ? null : _save,
              loading: _saving,
            ),
          ],
        ),
      ),
    );
  }
}
