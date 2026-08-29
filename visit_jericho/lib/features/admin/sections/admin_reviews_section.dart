import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';
import '../widgets/admin_review_detail_sheet.dart';

class AdminReviewsSection extends StatefulWidget {
  final String token;
  final String destinationSlug;

  const AdminReviewsSection({super.key, required this.token, required this.destinationSlug});

  @override
  State<AdminReviewsSection> createState() => _AdminReviewsSectionState();
}

class _AdminReviewsSectionState extends State<AdminReviewsSection> {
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
  void didUpdateWidget(covariant AdminReviewsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destinationSlug != widget.destinationSlug) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final resp = await _admin.listReviews(
      widget.token,
      destinationSlug: widget.destinationSlug,
    );
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      setState(() {
        _items = (resp.data['reviews'] as List? ?? [])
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

  Future<void> _delete(String id) async {
    await _admin.deleteReview(widget.token, id);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffoldBody(
      title: 'Reviews',
      subtitle: 'Moderate user reviews on landmarks.',
      child: _loading
          ? const Center(child: CircularProgressIndicator(color: AdminTheme.accent))
          : Column(
              children: [
                if (_error != null) AdminErrorBanner(message: _error!),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    color: AdminTheme.accent,
                    child: ListView.builder(
                      itemCount: _items.length,
                      itemBuilder: (_, i) {
                        final item = _items[i];
                        final profile = item['profiles'] is Map
                            ? Map<String, dynamic>.from(item['profiles'] as Map)
                            : <String, dynamic>{};
                        final landmark = item['landmarks'] is Map
                            ? Map<String, dynamic>.from(item['landmarks'] as Map)
                            : <String, dynamic>{};
                        final photoUrls = (item['photo_urls'] as List? ?? const [])
                            .map((e) => e.toString())
                            .where((u) => u.isNotEmpty)
                            .toList();
                        return AdminListTileCard(
                          title: landmark['title_en']?.toString() ?? 'Landmark',
                          subtitle:
                              '${profile['full_name'] ?? profile['email'] ?? 'User'} · ${item['comment'] ?? ''}${photoUrls.isNotEmpty ? ' · ${photoUrls.length} photo(s)' : ''}',
                          trailing: '★ ${item['rating']}',
                          onTap: () => showAdminReviewDetail(context, item),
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
