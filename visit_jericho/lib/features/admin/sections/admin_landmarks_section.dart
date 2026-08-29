import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';
import 'admin_landmark_form_page.dart';

class AdminLandmarksSection extends StatefulWidget {
  final String token;
  final String destinationSlug;

  const AdminLandmarksSection({super.key, required this.token, required this.destinationSlug});

  @override
  State<AdminLandmarksSection> createState() => _AdminLandmarksSectionState();
}

class _AdminLandmarksSectionState extends State<AdminLandmarksSection> {
  final _admin = AdminService();
  final _search = TextEditingController();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminLandmarksSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destinationSlug != widget.destinationSlug) _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final resp = await _admin.listLandmarks(widget.token, search: _search.text.trim(), destinationSlug: widget.destinationSlug);
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      final data = Map<String, dynamic>.from(resp.data as Map);
      setState(() {
        _items = (data['landmarks'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });
    } else {
      setState(() {
        _error = (resp.data is Map ? resp.data['error'] : null)?.toString() ?? 'Load failed';
        _loading = false;
      });
    }
  }

  Future<void> _openForm([Map<String, dynamic>? item]) async {
    Map<String, dynamic>? full = item;
    if (item != null) {
      final resp = await _admin.getLandmark(widget.token, item['slug'].toString());
      if (resp.statusCode == 200 && resp.data is Map) {
        full = Map<String, dynamic>.from(
          (resp.data as Map)['landmark'] as Map? ?? item,
        );
      }
    }
    if (!mounted) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminLandmarkFormPage(token: widget.token, destinationSlug: widget.destinationSlug, existing: full),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _delete(String slug) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AdminTheme.surface,
        title: const Text('Delete landmark?', style: TextStyle(color: AdminTheme.textPrimary)),
        content: Text(
          'Remove $slug permanently.',
          style: const TextStyle(color: AdminTheme.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AdminTheme.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _admin.deleteLandmark(widget.token, slug);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffoldBody(
      title: 'Landmarks',
      subtitle: 'Prices, locations, and trip types — reflected in visitor plans instantly.',
      action: AdminPrimaryButton(label: '+ Add', onPressed: () => _openForm()),
      child: Column(
        children: [
          TextField(
            controller: _search,
            style: AdminTheme.fieldTextStyle,
            decoration: AdminTheme.fieldDecoration('Search', hint: 'slug or title'),
            onSubmitted: (_) => _load(),
          ),
          const SizedBox(height: 12),
          if (_error != null) AdminErrorBanner(message: _error!),
          const AdminStatusLegend(),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AdminTheme.accent))
                : RefreshIndicator(
                    onRefresh: _load,
                    color: AdminTheme.accent,
                    child: ListView.builder(
                      itemCount: _items.length,
                      itemBuilder: (_, i) {
                        final item = _items[i];
                        final min = item['entry_cost_min'];
                        final max = item['entry_cost_max'];
                        final price = min == max ? '\$$min' : '\$$min–$max';
                        return AdminListTileCard(
                          title: item['title_en']?.toString() ?? '',
                          subtitle: '${item['slug']} · ${item['category'] ?? ''}',
                          trailing: price,
                          active: item['is_active'] != false,
                          onEdit: () => _openForm(item),
                          onDelete: () => _delete(item['slug'].toString()),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
