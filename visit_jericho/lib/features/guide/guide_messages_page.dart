import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/guide_service.dart';

class GuideMessagesPage extends StatefulWidget {
  const GuideMessagesPage({super.key});

  @override
  State<GuideMessagesPage> createState() => _GuideMessagesPageState();
}

class _GuideMessagesPageState extends State<GuideMessagesPage> {
  final _service = GuideService();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<String?> _token() async =>
      (await SharedPreferences.getInstance()).getString('access_token');

  Future<void> _load({bool silent = false}) async {
    final token = await _token();
    if (token == null || token.isEmpty) return;
    if (!silent && mounted) setState(() => _loading = true);

    try {
      final response = await _service.getGuideChatConversations(token);
      final raw = response.data is Map ? response.data['conversations'] : null;
      if (!mounted) return;
      setState(() {
        _items = raw is List
            ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : [];
        _error = response.statusCode == 200
            ? null
            : (response.data is Map ? response.data['error']?.toString() : 'Could not load messages.');
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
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
    if (now.year == d.year && now.month == d.month && now.day == d.day) {
      return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    }
    return '${d.day}/${d.month}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
        actions: [
          IconButton(onPressed: () => _load(), icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
              : _items.isEmpty
                  ? const Center(child: Text('No conversations yet.'))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          final other = item['other_profile'] is Map
                              ? Map<String, dynamic>.from(item['other_profile'] as Map)
                              : <String, dynamic>{};
                          final last = item['last_message'] is Map
                              ? Map<String, dynamic>.from(item['last_message'] as Map)
                              : <String, dynamic>{};
                          final name = (other['full_name'] ?? 'Conversation').toString();
                          final avatar = (other['avatar_url'] ?? '').toString();
                          final unread = int.tryParse((item['unread_count'] ?? 0).toString()) ?? 0;

                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
                                child: avatar.isEmpty ? Text(name.isEmpty ? '?' : name[0].toUpperCase()) : null,
                              ),
                              title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text(
                                (last['message'] ?? 'Start a conversation').toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(_time(last['created_at'] ?? item['updated_at']), style: const TextStyle(fontSize: 11)),
                                  if (unread > 0) ...[
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).colorScheme.primary,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        unread > 99 ? '99+' : '$unread',
                                        style: TextStyle(
                                          color: Theme.of(context).colorScheme.onPrimary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              onTap: () async {
                                await context.push('/guide/chat', extra: {
                                  'conversationId': item['id'].toString(),
                                  'name': name,
                                  'avatarUrl': avatar,
                                });
                                if (mounted) _load(silent: true);
                              },
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
