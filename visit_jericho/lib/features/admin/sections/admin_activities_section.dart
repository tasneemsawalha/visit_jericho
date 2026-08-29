import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';
import 'admin_activity_form_page.dart';

class AdminActivitiesSection extends StatefulWidget {
  final String token;
  final String destinationSlug;

  const AdminActivitiesSection({super.key, required this.token, required this.destinationSlug});

  @override
  State<AdminActivitiesSection> createState() => _AdminActivitiesSectionState();
}

class _AdminActivitiesSectionState extends State<AdminActivitiesSection> {
  final _admin = AdminService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminActivitiesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destinationSlug != widget.destinationSlug) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final resp = await _admin.listActivities(widget.token, destinationSlug: widget.destinationSlug);
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      setState(() {
        _items = (resp.data['activities'] as List? ?? [])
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
      final resp = await _admin.getActivity(widget.token, item['slug'].toString());
      if (resp.statusCode == 200 && resp.data is Map) {
        full = Map<String, dynamic>.from(
          (resp.data as Map)['activity'] as Map? ?? item,
        );
      }
    }
    if (!mounted) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminActivityFormPage(token: widget.token, destinationSlug: widget.destinationSlug, existing: full),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _delete(String slug) async {
    await _admin.deleteActivity(widget.token, slug);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffoldBody(
      title: 'Activities',
      subtitle: 'Experiences linked to landmarks — costs appear in itineraries.',
      action: AdminPrimaryButton(label: '+ Add', onPressed: () => _openForm()),
      child: _loading
          ? const Center(child: CircularProgressIndicator(color: AdminTheme.accent))
          : Column(
              children: [
                if (_error != null) AdminErrorBanner(message: _error!),
                const AdminStatusLegend(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    color: AdminTheme.accent,
                    child: ListView.builder(
                      itemCount: _items.length,
                      itemBuilder: (_, i) {
                        final item = _items[i];
                        final min = item['cost_min'];
                        final max = item['cost_max'];
                        return AdminListTileCard(
                          title: item['title_en']?.toString() ?? '',
                          subtitle: '${item['slug']} · ${item['activity_type']}',
                          trailing: '\$$min–$max',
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
