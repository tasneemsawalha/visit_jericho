import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../data/support_chat_service.dart';
import '../admin_theme.dart';

class AdminSupportMessagesSection extends StatefulWidget {
  final String token;

  const AdminSupportMessagesSection({
    super.key,
    required this.token,
  });

  @override
  State<AdminSupportMessagesSection> createState() =>
      _AdminSupportMessagesSectionState();
}

class _AdminSupportMessagesSectionState
    extends State<AdminSupportMessagesSection> {
  final _service = SupportChatService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loading = true);

    try {
      final response = await _service.listConversations(widget.token);
      if (!mounted) return;
      final raw = response.data is Map ? response.data['conversations'] : null;
      setState(() {
        _items = raw is List
            ? raw
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList()
            : [];
        _error = response.statusCode == 200
            ? null
            : (response.data is Map
                ? (response.data['error'] ?? 'Could not load support messages.')
                    .toString()
                : 'Could not load support messages.');
        _loading = false;
      });
    } catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _time(dynamic value) {
    final d = DateTime.tryParse((value ?? '').toString())?.toLocal();
    if (d == null) return '';
    final now = DateTime.now();
    if (d.year == now.year && d.month == now.month && d.day == now.day) {
      return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    }
    return '${d.day}/${d.month}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Support Messages', style: AdminTheme.pageTitle),
                  const SizedBox(height: 4),
                  Text(
                    'Chat directly with visitors who need help.',
                    style: AdminTheme.pageSubtitle,
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => _load(),
              icon: const Icon(Icons.refresh_rounded),
              color: AdminTheme.accent,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: AdminTheme.glassPanel(
            padding: const EdgeInsets.all(8),
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AdminTheme.accent),
                  )
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _error!,
                            style: const TextStyle(color: AdminTheme.danger),
                          ),
                        ),
                      )
                    : _items.isEmpty
                        ? const Center(
                            child: Text(
                              'No support conversations yet.',
                              style: TextStyle(color: AdminTheme.textMuted),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              itemCount: _items.length,
                              separatorBuilder: (_, __) => const Divider(
                                color: AdminTheme.border,
                                height: 1,
                              ),
                              itemBuilder: (context, index) {
                                final item = _items[index];
                                final user = item['user_profile'] is Map
                                    ? Map<String, dynamic>.from(
                                        item['user_profile'] as Map,
                                      )
                                    : <String, dynamic>{};
                                final last = item['last_message'] is Map
                                    ? Map<String, dynamic>.from(
                                        item['last_message'] as Map,
                                      )
                                    : <String, dynamic>{};
                                final name =
                                    (user['full_name'] ?? user['email'] ?? 'Visitor')
                                        .toString();
                                final avatar = (user['avatar_url'] ?? '').toString();
                                final role = (user['role'] ?? 'visitor').toString();
                                final unread = int.tryParse(
                                      (item['unread_count'] ?? 0).toString(),
                                    ) ??
                                    0;

                                return ListTile(
                                  leading: CircleAvatar(
                                    backgroundImage: avatar.isNotEmpty
                                        ? NetworkImage(avatar)
                                        : null,
                                    child: avatar.isEmpty
                                        ? Text(
                                            name.isEmpty
                                                ? '?'
                                                : name[0].toUpperCase(),
                                          )
                                        : null,
                                  ),
                                  title: Text(
                                    name,
                                    style: const TextStyle(
                                      color: AdminTheme.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${role.toUpperCase()} • ${(last['message'] ?? 'New support conversation').toString()}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AdminTheme.textMuted,
                                    ),
                                  ),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        _time(last['created_at'] ??
                                            item['updated_at']),
                                        style: const TextStyle(
                                          color: AdminTheme.textMuted,
                                          fontSize: 11,
                                        ),
                                      ),
                                      if (unread > 0) ...[
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AdminTheme.accent,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            unread > 99 ? '99+' : '$unread',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  onTap: () async {
                                    await context.push(
                                      '/support/chat/${item['id']}',
                                      extra: {
                                        'title': name,
                                        'avatarUrl': avatar,
                                      },
                                    );
                                    if (mounted) _load(silent: true);
                                  },
                                );
                              },
                            ),
                          ),
          ),
        ),
      ],
    );
  }
}
