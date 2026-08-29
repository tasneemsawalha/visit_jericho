import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/auth_service.dart';
import '../../data/chat_service.dart';
import '../auth/auth_locale.dart';
import '../../shared/navigation_helpers.dart';
import '../../shared/planner_launch_provider.dart';
import '../../shared/role_config.dart';
import '../../shared/role_shell_tab_provider.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../../core/app_colors.dart';
import '../../core/app_palette.dart';

class AiChatPage extends ConsumerStatefulWidget {
  final bool embedInShell;

  const AiChatPage({super.key, this.embedInShell = false});

  @override
  ConsumerState<AiChatPage> createState() => _AiChatPageState();
}

class _ChatMessage {
  final String id;
  final String role;
  final String content;
  final DateTime? createdAt;
  final Map<String, dynamic>? planAssist;

  _ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    this.createdAt,
    this.planAssist,
  });

  factory _ChatMessage.fromJson(Map<String, dynamic> json) => _ChatMessage(
        id: (json['id'] ?? '').toString(),
        role: (json['role'] ?? 'assistant').toString(),
        content: (json['content'] ?? '').toString(),
        createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()),
      );

  bool get isUser => role == 'user';
  bool get hasPlanAssist => planAssist?['applied'] == true;
}

class _ChatSession {
  final String id;
  final String title;
  final DateTime? updatedAt;

  _ChatSession({
    required this.id,
    required this.title,
    this.updatedAt,
  });

  factory _ChatSession.fromJson(Map<String, dynamic> json) => _ChatSession(
        id: (json['id'] ?? '').toString(),
        title: (json['title'] ?? 'Chat').toString(),
        updatedAt: DateTime.tryParse((json['updated_at'] ?? '').toString()),
      );
}

class _AiChatPageState extends ConsumerState<AiChatPage> {
  final _chat = ChatService();
  final _auth = AuthService();
  final _input = TextEditingController();
  final _scroll = ScrollController();

  String? _token;
  String? _sessionId;
  String _userRole = 'visitor';
  String? _modelName;
  bool _aiEnabled = true;
  bool _booting = true;
  bool _sending = false;
  String? _error;
  List<_ChatMessage> _messages = [];
  List<_ChatSession> _sessions = [];
  List<String> _suggestions = [];
  bool _planMode = false;
 String _cityName = 'Destination';
String _cityNameAr = 'الوجهة';

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  String _t(String en, String ar) => _isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      context.go('/signin');
      return;
    }

    final configResp = await _chat.getConfig();
    if (configResp.statusCode == 200 && configResp.data is Map) {
      final config = Map<String, dynamic>.from(configResp.data as Map)['config'];
      if (config is Map) {
        _aiEnabled = config['enabled'] == true;
        _modelName = config['model']?.toString();
      }
    }

    final profileResp = await _auth.getProfile(token);
    if (profileResp.statusCode == 200 && profileResp.data is Map) {
      final data = Map<String, dynamic>.from(profileResp.data as Map);
      final profile = data['profile'] as Map<String, dynamic>?;

      debugPrint('AI PROFILE = $profile');
debugPrint(
  'AI CITY = ${profile?['city']} | DESTINATION = ${profile?['destination_slug']}',
);
      _userRole = (profile?['role'] ?? 'visitor').toString();
      
    }

    await _loadSuggestions(token);
    await _loadSessions(token);

    if (!mounted) return;
    setState(() {
      _token = token;
      _booting = false;
    });
  }

  Future<void> _loadSuggestions(
  String token
) async {
  final locale =
      _isArabic ? 'ar' : 'en';

  final resp =
      await _chat.getSuggestions(
    token,
    locale: locale,
  );

  if (
    resp.statusCode == 200 &&
    resp.data is Map
  ) {
    final data =
        Map<String, dynamic>.from(
      resp.data as Map,
    );

    final list =
        (data['suggestions']
                    as List? ??
                [])
            .map(
              (e) => e.toString()
            )
            .where(
              (e) => e.isNotEmpty
            )
            .toList();

    final destination =
        data['destination'] is Map
            ? Map<String, dynamic>.from(
                data['destination']
                    as Map
              )
            : null;

    if (!mounted) return;

    setState(() {
      _suggestions = list;

      final nameEn =
          (
            destination?['nameEn'] ??
            ''
          )
              .toString()
              .trim();

      final nameAr =
          (
            destination?['nameAr'] ??
            ''
          )
              .toString()
              .trim();

      if (nameEn.isNotEmpty) {
        _cityName = nameEn;
      }

      if (nameAr.isNotEmpty) {
        _cityNameAr = nameAr;
      }
    });
  }
}

  Future<void> _loadSessions(String token) async {
    final resp = await _chat.listSessions(token);
    if (resp.statusCode == 200 && resp.data is Map) {
      final list = (resp.data['sessions'] as List? ?? [])
          .whereType<Map>()
          .map((e) => _ChatSession.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (mounted) setState(() => _sessions = list);
    }
  }

  Future<void> _loadSession(String sessionId) async {
    final token = _token;
    if (token == null) return;
    setState(() {
      _error = null;
      _sessionId = sessionId;
      _messages = [];
    });

    final resp = await _chat.getMessages(token, sessionId);
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      final data = Map<String, dynamic>.from(resp.data as Map);
      final messages = (data['messages'] as List? ?? [])
          .whereType<Map>()
          .map((e) => _ChatMessage.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      setState(() => _messages = messages);
      _scrollToBottom();
    } else {
      setState(() {
        _error = (resp.data is Map ? resp.data['error'] : null)?.toString() ??
            _t('Could not load chat.', 'تعذّر تحميل المحادثة.');
      });
    }
  }

  void _startNewChat() {
    setState(() {
      _sessionId = null;
      _messages = [];
      _error = null;
    });
  }

  Future<void> _send([String? preset]) async {
    if (_planMode) {
      await _sendPlanAssist(preset);
      return;
    }
    final token = _token;
    final text = (preset ?? _input.text).trim();
    if (token == null || text.isEmpty || _sending) return;
    if (!_aiEnabled) {
      setState(() {
        _error = _t(
          'AI assistant is not configured on the server.',
          'المساعد الذكي غير مُعدّ على الخادم.',
        );
      });
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
      _messages = [
        ..._messages,
        _ChatMessage(id: 'local-${DateTime.now().millisecondsSinceEpoch}', role: 'user', content: text),
      ];
    });
    _input.clear();
    _scrollToBottom();

    final resp = await _chat.sendMessage(
      token,
      message: text,
      sessionId: _sessionId,
      locale: _isArabic ? 'ar' : 'en',
    );

    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      final data = Map<String, dynamic>.from(resp.data as Map);
      final reply = (data['reply'] ?? '').toString();
      _sessionId = data['sessionId']?.toString() ?? _sessionId;
      final suggestions = (data['suggestions'] as List? ?? [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();

      setState(() {
        _sending = false;
        _messages = [
          ..._messages,
          _ChatMessage(
            id: 'assistant-${DateTime.now().millisecondsSinceEpoch}',
            role: 'assistant',
            content: reply,
          ),
        ];
        if (suggestions.isNotEmpty) _suggestions = suggestions;
      });
      await _loadSessions(token);
      _scrollToBottom();
      return;
    }

    setState(() {
      _sending = false;
      _error = (resp.data is Map ? resp.data['error'] : null)?.toString() ??
          _t('Could not get a reply.', 'تعذّر الحصول على رد.');
      if (_messages.isNotEmpty && _messages.last.isUser) {
        _messages = _messages.sublist(0, _messages.length - 1);
      }
    });
  }

  Future<void> _sendPlanAssist([String? preset]) async {
    final token = _token;
    final text = (preset ?? _input.text).trim();
    if (token == null || text.isEmpty || _sending) return;
    if (!_aiEnabled) {
      setState(() {
        _error = _t(
          'AI assistant is not configured on the server.',
          'المساعد الذكي غير مُعدّ على الخادم.',
        );
      });
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
      _messages = [
        ..._messages,
        _ChatMessage(id: 'local-${DateTime.now().millisecondsSinceEpoch}', role: 'user', content: text),
      ];
    });
    _input.clear();
    _scrollToBottom();

    final resp = await _chat.planAssist(
      token,
      message: text,
      sessionId: _sessionId,
      locale: _isArabic ? 'ar' : 'en',
    );

    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      final data = Map<String, dynamic>.from(resp.data as Map);
      final reply = (data['reply'] ?? '').toString();
      _sessionId = data['sessionId']?.toString() ?? _sessionId;
      final planAssist = data['planAssist'] is Map
          ? Map<String, dynamic>.from(data['planAssist'] as Map)
          : null;

      setState(() {
        _sending = false;
        _messages = [
          ..._messages,
          _ChatMessage(
            id: 'assistant-${DateTime.now().millisecondsSinceEpoch}',
            role: 'assistant',
            content: reply,
            planAssist: planAssist,
          ),
        ];
      });
      await _loadSessions(token);
      _scrollToBottom();
      return;
    }

    setState(() {
      _sending = false;
      _error = (resp.data is Map ? resp.data['error'] : null)?.toString() ??
          _t('Could not build a plan.', 'تعذّر بناء الخطة.');
      if (_messages.isNotEmpty && _messages.last.isUser) {
        _messages = _messages.sublist(0, _messages.length - 1);
      }
    });
  }

  void _openPlanOnMap(Map<String, dynamic> planAssist) {
    final routeId = planAssist['routeId']?.toString();
    final landmarks = (planAssist['landmarks'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final slugs = landmarks
        .map((lm) => (lm['slug'] ?? '').toString())
        .where((s) => s.isNotEmpty)
        .toList();
    final title = _isArabic
        ? (planAssist['routeTitleAr'] ?? planAssist['routeTitle'] ?? '').toString()
        : (planAssist['routeTitle'] ?? '').toString();

    ref.read(plannerLaunchProvider.notifier).state = PlannerLaunchRequest(
      routeId: routeId,
      slugs: slugs.isNotEmpty ? slugs : null,
      title: title.isNotEmpty ? title : null,
      nonce: DateTime.now().millisecondsSinceEpoch,
    );

    if (widget.embedInShell) {
      ref.read(roleShellTabProvider.notifier).state = 2;
      return;
    }

    final params = <String, String>{};
    if (routeId != null && routeId.isNotEmpty) params['routeId'] = routeId;
    if (slugs.isNotEmpty) params['slugs'] = slugs.join(',');
    if (title.isNotEmpty) params['title'] = title;
    final query = params.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');
    context.push(query.isEmpty ? '/planner' : '/planner?$query');
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _openHistory() async {
    final token = _token;
    if (token == null) return;
    await _loadSessions(token);
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final palette = ctx.palette;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t('Chat history', 'سجل المحادثات'),
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (_sessions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        _t('No previous chats yet.', 'لا توجد محادثات سابقة.'),
                        style: TextStyle(color: palette.textMuted),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _sessions.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final session = _sessions[i];
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(color: palette.borderLight),
                          ),
                          tileColor: palette.surfaceElevated,
                          title: Text(
                            session.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          trailing: Icon(Icons.chevron_right_rounded,
                              color: palette.textMuted),
                          onTap: () {
                            Navigator.pop(ctx);
                            _loadSession(session.id);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final roleExp = experienceForRole(_userRole);
    final accent = roleExp.accentColor;

    if (_booting) {
      return Scaffold(
        backgroundColor: palette.background,
        body: _background(
          accent,
          Center(child: CircularProgressIndicator(color: AppColors.accent)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: palette.background,
      body: _background(
        accent,
        SafeArea(
          child: Directionality(
            textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
            child: Column(
              children: [
                _topBar(accent),
                Expanded(child: _messageArea(accent)),
                if (_error != null) _errorBanner(),
                if (_messages.isEmpty && !_sending) _suggestionsRow(accent),
                _composer(accent),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _background(Color accent, Widget child) {
    if (widget.embedInShell) return child;

    final palette = context.palette;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: palette.background),
        Positioned(
          top: -80,
          right: -40,
          child: Container(
            width: 220,
            height: 220,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.08),
            ),
          ),
        ),
        child,
      ],
    );
  }

  Widget _topBar(Color accent) {
  final palette = context.palette;

  final isMobile =
      MediaQuery.sizeOf(context).width < 600;

  if (isMobile) {
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(
        8,
        8,
        8,
        6,
      ),
      child: Column(
        children: [
          Row(
            children: [
              if (!widget.embedInShell)
                IconButton(
                  onPressed: () => safeBack(
                    context,
                    fallbackRoute: '/visitor',
                  ),
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    color: palette.textPrimary,
                  ),
                ),

              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(
                    alpha: 0.1,
                  ),
                  borderRadius:
                      BorderRadius.circular(13),
                  border: Border.all(
                    color: accent.withValues(
                      alpha: 0.25,
                    ),
                  ),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: accent,
                  size: 21,
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      _t(
                        '$_cityName Guide AI',
                        'مرشد $_cityNameAr الذكي',
                      ),
                      maxLines: 1,
                      overflow:
                          TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(
                            fontWeight:
                                FontWeight.w800,
                            fontSize: 15,
                          ),
                    ),
                    Text(
                      _modelName != null
                          ? 'SambaNova · $_modelName'
                          : _t(
                              'Powered by SambaNova',
                              'مدعوم من SambaNova',
                            ),
                      maxLines: 1,
                      overflow:
                          TextOverflow.ellipsis,
                      style: TextStyle(
                        color:
                            palette.textMuted,
                        fontSize: 10,
                        fontWeight:
                            FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip: _t(
                  'New chat',
                  'محادثة جديدة',
                ),
                onPressed: _startNewChat,
                icon: Icon(
                  Icons.add_comment_rounded,
                  color:
                      palette.textSecondary,
                ),
              ),

              IconButton(
                tooltip:
                    _t('History', 'السجل'),
                onPressed: _openHistory,
                icon: Icon(
                  Icons.history_rounded,
                  color:
                      palette.textSecondary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 4),

          const Align(
            alignment:
                AlignmentDirectional.centerEnd,
            child: AppTopControls(
              compact: true,
            ),
          ),
        ],
      ),
    );
  }

  // Desktop / tablet layout
  return Padding(
    padding:
        const EdgeInsets.fromLTRB(
      8,
      8,
      12,
      8,
    ),
    child: Row(
      children: [
        if (!widget.embedInShell)
          IconButton(
            onPressed: () => safeBack(
              context,
              fallbackRoute: '/visitor',
            ),
            icon: Icon(
              Icons.arrow_back_rounded,
              color: palette.textPrimary,
            ),
          ),

        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color:
                accent.withValues(alpha: 0.1),
            borderRadius:
                BorderRadius.circular(14),
            border: Border.all(
              color:
                  accent.withValues(alpha: 0.25),
            ),
          ),
          child: Icon(
            Icons.auto_awesome_rounded,
            color: accent,
            size: 22,
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                _t(
                  '$_cityName Guide AI',
                  'مرشد $_cityNameAr الذكي',
                ),
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(
                      fontWeight:
                          FontWeight.w800,
                    ),
              ),
              Text(
                _modelName != null
                    ? 'SambaNova · $_modelName'
                    : _t(
                        'Powered by SambaNova',
                        'مدعوم من SambaNova',
                      ),
                maxLines: 1,
                overflow:
                    TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textMuted,
                  fontSize: 11,
                  fontWeight:
                      FontWeight.w600,
                ),
              ),
            ],
          ),
        ),

        const AppTopControls(
          compact: true,
        ),

        IconButton(
          tooltip:
              _t('New chat', 'محادثة جديدة'),
          onPressed: _startNewChat,
          icon: Icon(
            Icons.add_comment_rounded,
            color: palette.textSecondary,
          ),
        ),

        IconButton(
          tooltip: _t('History', 'السجل'),
          onPressed: _openHistory,
          icon: Icon(
            Icons.history_rounded,
            color: palette.textSecondary,
          ),
        ),
      ],
    ),
  );
}

  Widget _messageArea(Color accent) {
    if (_messages.isEmpty && !_sending) {
      return _emptyState(accent);
    }

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: _messages.length + (_sending ? 1 : 0),
      itemBuilder: (_, i) {
        if (_sending && i == _messages.length) {
          return _typingBubble(accent);
        }
        return _messageBubble(_messages[i], accent);
      },
    );
  }

  Widget _emptyState(Color accent) {
  final palette = context.palette;

  return LayoutBuilder(
    builder: (context, constraints) {
      final minHeight =
          constraints.maxHeight > 56
              ? constraints.maxHeight - 56
              : 0.0;

      return SingleChildScrollView(
        keyboardDismissBehavior:
            ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: minHeight,
          ),
          child: Center(
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: AppSurface.accentCard(
                context,
                accent,
                radius: 28,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.travel_explore_rounded,
                    color: accent,
                    size: 42,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _t(
                      'Ask anything about $_cityName',
                      'اسأل أي شيء عن $_cityNameAr',
                    ),
                    textAlign: TextAlign.center,
                    style:
                        Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _t(
                      'Ask about $_cityName — or enable Plan mode to build a map-ready route from your words.',
                      'اسأل عن $_cityNameAr — أو فعّل وضع التخطيط لبناء مسار على الخريطة من كلامك.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

  Widget _messageBubble(_ChatMessage message, Color accent) {
    final palette = context.palette;
    final isUser = message.isUser;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        margin: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isUser ? AppColors.accent : palette.surface,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isUser ? 18 : 6),
                  bottomRight: Radius.circular(isUser ? 6 : 18),
                ),
                border: Border.all(
                  color: isUser ? AppColors.accent : palette.borderLight,
                ),
                boxShadow: isUser ? null : AppSurface.softShadow(context),
              ),
              child: Text(
                message.content,
                style: TextStyle(
                  color: isUser ? Colors.white : palette.textPrimary,
                  fontSize: 14,
                  height: 1.45,
                  fontWeight: isUser ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
            if (!isUser && message.hasPlanAssist && message.planAssist != null)
              _planAssistCard(message.planAssist!, accent),
          ],
        ),
      ),
    );
  }

  Widget _planAssistCard(Map<String, dynamic> planAssist, Color accent) {
    final palette = context.palette;
    final landmarks = (planAssist['landmarks'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .take(4)
        .toList();
    final stopCount = (planAssist['stopCount'] as num?)?.toInt() ?? landmarks.length;
    final duration = (planAssist['durationLabel'] ?? '').toString();
    final budget = (planAssist['budgetLabel'] ?? '').toString();
    final costMin = (planAssist['estimatedCostMin'] as num?)?.toDouble() ?? 0;
    final costMax = (planAssist['estimatedCostMax'] as num?)?.toDouble() ?? 0;
    final costLabel = (planAssist['estimatedCostLabel'] ?? '').toString();

    return Container(
      width: 300,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
        boxShadow: AppSurface.softShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.route_rounded, color: accent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _t('Trip plan ready', 'الخطة جاهزة'),
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(
                '$stopCount ${_t('stops', 'محطات')}',
                style: TextStyle(
                  color: palette.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (duration.isNotEmpty || budget.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              [duration, budget].where((s) => s.isNotEmpty).join(' · '),
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (landmarks.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...landmarks.map((lm) {
              final name = _isArabic
                  ? ((lm['titleAr'] ?? lm['title'] ?? '').toString())
                  : ((lm['title'] ?? lm['titleAr'] ?? '').toString());
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Icon(Icons.place_outlined, size: 14, color: accent.withValues(alpha: 0.8)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: palette.textPrimary),
                      ),
                    ),
                  ],
                ),
              );
            }),
            if (stopCount > landmarks.length)
              Text(
                _t(
                  '+ ${stopCount - landmarks.length} more',
                  '+ ${stopCount - landmarks.length} أخرى',
                ),
                style: TextStyle(fontSize: 11, color: palette.textMuted),
              ),
          ],
          if (costMax > 0) ...[
            const SizedBox(height: 8),
            Text(
              _t(
                'Entry ~\$${costMin.toStringAsFixed(0)}–\$${costMax.toStringAsFixed(0)}',
                'الدخول ~\$${costMin.toStringAsFixed(0)}–\$${costMax.toStringAsFixed(0)}',
              ),
              style: TextStyle(fontSize: 11, color: palette.textSecondary),
            ),
          ] else if (costLabel.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _t('Cost $costLabel', 'التكلفة $costLabel'),
              style: TextStyle(fontSize: 11, color: palette.textSecondary),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _openPlanOnMap(planAssist),
              icon: const Icon(Icons.map_rounded, size: 18),
              label: Text(_t('Open on map', 'عرض على الخريطة')),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _typingBubble(Color accent) {
    final palette = context.palette;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: AppSurface.card(context,radius: 18, shadow: false),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: accent,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              _t('Thinking…', 'يفكّر…'),
              style: TextStyle(color: palette.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _suggestionsRow(Color accent) {
    if (_suggestions.isEmpty) return const SizedBox.shrink();
    final palette = context.palette;
    return SizedBox(
      height: 54,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _suggestions.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final text = _suggestions[i];
          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _sending ? null : () => _send(text),
              borderRadius: BorderRadius.circular(999),
              child: Ink(
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                  boxShadow: AppSurface.softShadow(context),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Text(
                    text,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _errorBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFCA5A5).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFCA5A5).withValues(alpha: 0.35)),
      ),
      child: Text(_error!, style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12)),
    );
  }

  Widget _composer(Color accent) {
    final palette = context.palette;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 12 + MediaQuery.of(context).padding.bottom * 0.0),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.borderLight)),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilterChip(
              selected: _planMode,
              showCheckmark: false,
              avatar: Icon(
                _planMode ? Icons.map_rounded : Icons.chat_bubble_outline_rounded,
                size: 18,
                color: _planMode ? Colors.white : accent,
              ),
              label: Text(
                _planMode
                    ? _t('Plan mode · builds map route', 'وضع التخطيط · يبني مساراً')
                    : _t('Chat mode', 'وضع المحادثة'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _planMode ? Colors.white : palette.textPrimary,
                ),
              ),
              selectedColor: accent,
              backgroundColor: palette.surfaceElevated,
              side: BorderSide(
                color: _planMode ? accent : palette.borderLight,
              ),
              onSelected: (value) => setState(() => _planMode = value),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: _planMode
                        ? _t(
                            'e.g. half-day heritage route, medium budget…',
                            'مثلاً: نصف يوم تراثي بميزانية متوسطة…',
                          )
                        : _t('Ask about $_cityName…', 'اسأل عن $_cityNameAr…'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: _sending ? null : () => _send(),
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Icon(_planMode ? Icons.route_rounded : Icons.send_rounded, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
