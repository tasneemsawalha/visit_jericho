import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/guide_service.dart';

class GuideConversationPage extends StatefulWidget {
  final String conversationId;
  final String name;
  final String avatarUrl;

  const GuideConversationPage({
    super.key,
    required this.conversationId,
    required this.name,
    this.avatarUrl = '',
  });

  @override
  State<GuideConversationPage> createState() => _GuideConversationPageState();
}

class _GuideConversationPageState extends State<GuideConversationPage> {
  final _service = GuideService();
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  String _myProfileId = '';
  bool _loading = true;
  bool _sending = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<String?> _token() async =>
      (await SharedPreferences.getInstance()).getString('access_token');

  Future<void> _load({bool silent = false}) async {
    final token = await _token();
    if (token == null || token.isEmpty) return;

    final response = await _service.getGuideChatMessages(token, widget.conversationId);
    if (!mounted || response.statusCode != 200 || response.data is! Map) {
      if (!silent && mounted) setState(() => _loading = false);
      return;
    }

    final data = Map<String, dynamic>.from(response.data as Map);
    final raw = data['messages'];

    final prefs = await SharedPreferences.getInstance();
    final cachedProfileId = prefs.getString('profile_id') ?? '';

    if (!mounted) return;
    setState(() {
      _messages = raw is List
          ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : [];
      _myProfileId = cachedProfileId;
      if (_myProfileId.isEmpty) {
        _myProfileId = (data['current_profile_id'] ?? '').toString();
      }
      _loading = false;
    });
    if (!silent) _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    final token = await _token();
    if (token == null || token.isEmpty) return;

    setState(() => _sending = true);
    final response = await _service.sendGuideChatMessage(
      token,
      widget.conversationId,
      text,
    );
    if (!mounted) return;
    setState(() => _sending = false);

    if (response.statusCode == 201) {
      _controller.clear();
      await _load(silent: true);
      _scrollToBottom();
    } else {
      final message = response.data is Map
          ? (response.data['error'] ?? 'Could not send message.').toString()
          : 'Could not send message.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  String _messageTime(dynamic value) {
    final d = DateTime.tryParse((value ?? '').toString())?.toLocal();
    if (d == null) return '';
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundImage: widget.avatarUrl.isNotEmpty ? NetworkImage(widget.avatarUrl) : null,
              child: widget.avatarUrl.isEmpty
                  ? Text(widget.name.isEmpty ? '?' : widget.name[0].toUpperCase())
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(widget.name, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? const Center(child: Text('Say hello 👋'))
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final msg = _messages[index];
                          final sender = (msg['sender_profile_id'] ?? '').toString();
                          final mine = _myProfileId.isNotEmpty && sender == _myProfileId;
                          return Align(
                            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 520),
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: mine
                                    ? Theme.of(context).colorScheme.primaryContainer
                                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text((msg['message'] ?? '').toString()),
                                  const SizedBox(height: 4),
                                  Text(
                                    _messageTime(msg['created_at']),
                                    style: Theme.of(context).textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 5,
                      textInputAction: TextInputAction.newline,
                      decoration: const InputDecoration(
                        hintText: 'Message...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
