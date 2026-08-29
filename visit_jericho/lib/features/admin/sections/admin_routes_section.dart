import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';
import 'admin_route_form_page.dart';

class AdminRoutesSection extends StatefulWidget {
  final String token;
  final String destinationSlug;

  const AdminRoutesSection({super.key, required this.token, required this.destinationSlug});

  @override
  State<AdminRoutesSection> createState() => _AdminRoutesSectionState();
}

class _AdminRoutesSectionState extends State<AdminRoutesSection> {
  final _admin = AdminService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminRoutesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destinationSlug != widget.destinationSlug) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final resp = await _admin.listRoutes(widget.token, destinationSlug: widget.destinationSlug);
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      setState(() {
        _items = (resp.data['routes'] as List? ?? [])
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

  List<Map<String, dynamic>> get _filtered {
    if (_filter == 'all') return _items;
    return _items.where((r) => r['target_role'] == _filter).toList();
  }

  Future<void> _openForm([Map<String, dynamic>? item]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminRouteFormPage(token: widget.token, destinationSlug: widget.destinationSlug, existing: item),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _delete(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AdminTheme.surface,
        title: const Text('Delete route?', style: TextStyle(color: AdminTheme.textPrimary)),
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
    await _admin.deleteRoute(widget.token, id);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffoldBody(
      title: 'Routes',
      subtitle: 'Visitor, student, and family route pools — add stops and control trip types.',
      action: AdminPrimaryButton(label: '+ Add', onPressed: () => _openForm()),
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['all', 'visitor', 'student', 'family'].map((role) {
                return AdminFilterChip(
                  label: role == 'all' ? 'All roles' : role,
                  selected: _filter == role,
                  onTap: () => setState(() => _filter = role),
                );
              }).toList(),
            ),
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
                      itemCount: _filtered.length,
                      itemBuilder: (_, i) {
                        final item = _filtered[i];
                        return AdminListTileCard(
                          title: item['title_en']?.toString() ?? '',
                          subtitle:
                              '${item['id']} · ${item['target_role']} · ${item['trip_type']}',
                          trailing: '${item['min_stops']}-${item['max_stops']} stops',
                          active: item['is_active'] != false,
                          onEdit: () => _openForm(item),
                          onDelete: () => _delete(item['id'].toString()),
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
