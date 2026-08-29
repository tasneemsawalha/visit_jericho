import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../admin_theme.dart';

class AdminDestinationPicker extends StatefulWidget {
  final String token;
  final String value;
  final ValueChanged<String> onChanged;
  final ValueChanged<Map<String, dynamic>>? onDestinationChanged;

  const AdminDestinationPicker({
    super.key,
    required this.token,
    required this.value,
    required this.onChanged,
    this.onDestinationChanged,
  });

  @override
  State<AdminDestinationPicker> createState() => _AdminDestinationPickerState();
}

class _AdminDestinationPickerState extends State<AdminDestinationPicker> {
  final _admin = AdminService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final response = await _admin.listDestinations(widget.token);
    if (!mounted) return;

    if (response.statusCode == 200 && response.data is Map) {
      final data = Map<String, dynamic>.from(response.data as Map);
      final items = (data['destinations'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .where((item) => item['is_active'] != false)
          .toList();
      setState(() {
        _items = items;
        _loading = false;
        _error = items.isEmpty ? 'No active cities found' : null;
      });
      return;
    }

    setState(() {
      _loading = false;
      _error = 'Could not load cities';
    });
  }

  String _label(Map<String, dynamic> item) {
    final title = (item['title_en'] ?? item['city_en'] ?? item['slug'] ?? '').toString();
    final country = (item['country_en'] ?? item['country'] ?? '').toString();
    return country.isEmpty ? title : '$title, $country';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const LinearProgressIndicator(minHeight: 3);
    }
    if (_error != null) {
      return Row(
        children: [
          Expanded(child: Text(_error!, style: const TextStyle(color: Colors.redAccent))),
          TextButton(onPressed: () { setState(() => _loading = true); _load(); }, child: const Text('Retry')),
        ],
      );
    }

    String? safeValue = widget.value;
    if (!_items.any((item) => item['slug']?.toString() == safeValue)) {
      safeValue = _items.isEmpty ? null : _items.first['slug']?.toString();
    }

    return DropdownButtonFormField<String>(
      value: safeValue,
      dropdownColor: AdminTheme.surfaceHigh,
      style: AdminTheme.fieldTextStyle,
      decoration: AdminTheme.fieldDecoration('Destination'),
      items: _items
          .map((item) => DropdownMenuItem<String>(
                value: item['slug']?.toString(),
                child: Text(_label(item)),
              ))
          .toList(),
      onChanged: (value) {
        if (value == null) return;
        widget.onChanged(value);
        final item = _items.firstWhere((entry) => entry['slug']?.toString() == value);
        widget.onDestinationChanged?.call(item);
      },
      validator: (value) => value == null || value.isEmpty ? 'Select a destination' : null,
    );
  }
}
