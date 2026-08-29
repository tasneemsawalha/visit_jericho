import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/support_chat_service.dart';

class SupportChatPage extends StatefulWidget {
  const SupportChatPage({super.key});

  @override
  State<SupportChatPage> createState() => _SupportChatPageState();
}

class _SupportChatPageState extends State<SupportChatPage> {
  final _service = SupportChatService();
  String? _error;

  @override
  void initState() {
    super.initState();
    _openConversation();
  }

  Future<void> _openConversation() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) {
      if (mounted) context.go('/signin');
      return;
    }

    try {
      final response = await _service.startConversation(token);
      if (!mounted) return;

      if (response.statusCode == 200 && response.data is Map) {
        final data = Map<String, dynamic>.from(response.data as Map);
        final conversation = data['conversation'] is Map
            ? Map<String, dynamic>.from(data['conversation'] as Map)
            : <String, dynamic>{};
        final id = (conversation['id'] ?? '').toString();
        if (id.isNotEmpty) {
          context.go(
            '/support/chat/$id',
            extra: const {
              'title': 'Visit Jericho Support',
              'avatarUrl': '',
            },
          );
          return;
        }
      }

      setState(() {
        _error = response.data is Map
            ? (response.data['error'] ?? 'Could not open support chat.').toString()
            : 'Could not open support chat.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Support Chat')),
      body: Center(
        child: _error == null
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 42),
                    const SizedBox(height: 12),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () {
                        setState(() => _error = null);
                        _openConversation();
                      },
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
