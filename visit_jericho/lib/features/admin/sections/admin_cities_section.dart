import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../admin_error_utils.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';
import 'admin_city_form_page.dart';

class AdminCitiesSection extends StatefulWidget {
  final String token;
  final VoidCallback? onChanged;

  const AdminCitiesSection({
    super.key,
    required this.token,
    this.onChanged,
  });

  @override
  State<AdminCitiesSection> createState() => _AdminCitiesSectionState();
}

class _AdminCitiesSectionState extends State<AdminCitiesSection> {
  final _admin = AdminService();

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _cities = [];
  final Set<String> _updating = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    final response = await _admin.listDestinations(widget.token);
    if (!mounted) return;

    if (response.statusCode == 200 && response.data is Map) {
      final data = Map<String, dynamic>.from(response.data as Map);
      final cities = (data['destinations'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      setState(() {
        _cities = cities;
        _loading = false;
      });
      return;
    }

    setState(() {
      _error = adminResponseError(
        response.data,
        fallback: 'Could not load cities',
      );
      _loading = false;
    });
  }

  Future<void> _openForm([Map<String, dynamic>? city]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminCityFormPage(
          token: widget.token,
          existing: city,
        ),
      ),
    );

    if (changed == true) {
      await _load();
      widget.onChanged?.call();
    }
  }

  Future<void> _setActive(Map<String, dynamic> city, bool active) async {
    final slug = city['slug']?.toString() ?? '';
    if (slug.isEmpty || _updating.contains(slug)) return;

    setState(() => _updating.add(slug));
    final response = await _admin.updateDestination(
      widget.token,
      slug,
      {'is_active': active},
    );

    if (!mounted) return;
    setState(() => _updating.remove(slug));

    if (response.statusCode == 200) {
      await _load();
      widget.onChanged?.call();
      return;
    }

    setState(() {
      _error = adminResponseError(
        response.data,
        fallback: 'Could not update city status',
      );
    });
  }

  String _title(Map<String, dynamic> city) {
    return city['title_en']?.toString().trim().isNotEmpty == true
        ? city['title_en'].toString()
        : city['city']?.toString() ?? city['slug']?.toString() ?? 'City';
  }

  String _subtitle(Map<String, dynamic> city) {
    final arabic = city['title_ar']?.toString().trim() ?? '';
    final slug = city['slug']?.toString() ?? '';
    return arabic.isEmpty ? slug : '$arabic  •  $slug';
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffoldBody(
      title: 'Cities',
      subtitle: 'Add cities and control which destinations appear in the apps.',
      action: AdminPrimaryButton(
        label: 'Add city',
        onPressed: () => _openForm(),
      ),
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AdminTheme.accent),
            )
          : RefreshIndicator(
              onRefresh: _load,
              color: AdminTheme.accent,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (_error != null) AdminErrorBanner(message: _error!),
                  if (_cities.isEmpty)
                    AdminTheme.glassPanel(
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Column(
                          children: [
                            Icon(
                              Icons.location_city_rounded,
                              color: AdminTheme.textMuted,
                              size: 48,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'No cities found',
                              style: TextStyle(
                                color: AdminTheme.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Add the first city to start managing its content.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AdminTheme.textMuted),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ..._cities.map((city) {
                      final slug = city['slug']?.toString() ?? '';
                      final active = city['is_active'] != false;
                      final busy = _updating.contains(slug);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: AdminTheme.glassCard(radius: 16),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: AdminTheme.accent.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: const Icon(
                                  Icons.location_city_rounded,
                                  color: AdminTheme.accent,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _title(city),
                                      style: const TextStyle(
                                        color: AdminTheme.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      _subtitle(city),
                                      style: const TextStyle(
                                        color: AdminTheme.textMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (busy)
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AdminTheme.accent,
                                    ),
                                  ),
                                )
                              else
                                Switch.adaptive(
                                  value: active,
                                  activeTrackColor:
                                      AdminTheme.success.withValues(alpha: 0.55),
                                  onChanged: (value) => _setActive(city, value),
                                ),
                              IconButton(
                                tooltip: 'Edit city',
                                onPressed: () => _openForm(city),
                                icon: const Icon(
                                  Icons.edit_rounded,
                                  color: AdminTheme.accent,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}
