import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/auth_service.dart';

class TimeTravelPage extends StatefulWidget {
  final String landmarkSlug;
  final String landmarkName;
  final String currentImageUrl;
  final String periodLabel;
  final String historicalContext;
  final bool isArabic;

  const TimeTravelPage({
    super.key,
    required this.landmarkSlug,
    required this.landmarkName,
    required this.currentImageUrl,
    required this.periodLabel,
    required this.historicalContext,
    this.isArabic = false,
  });

  @override
  State<TimeTravelPage> createState() => _TimeTravelPageState();
}

class _TimeTravelPageState extends State<TimeTravelPage>
    with SingleTickerProviderStateMixin {
  final AuthService _auth = AuthService();

  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;

  bool _loading = true;
  String? _error;
  String? _historicalImageUrl;
  String? _source;
  String? _disclaimer;
  String? _disclaimerAr;

  double _comparisonPosition = 0.5;

  Timer? _typingTimer;
  int _portalIndex = 0;
  String _visibleStory = '';

  List<String> get _portalYears => <String>[
        '2026',
        '1900',
        '1500',
        '1000',
        widget.periodLabel,
      ];

  String _t(String en, String ar) => widget.isArabic ? ar : en;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    );

    _loadHistoricalImage();
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadHistoricalImage() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final preferences = await SharedPreferences.getInstance();
      final token = preferences.getString('access_token');

      if (token == null || token.isEmpty) {
        throw Exception(
          _t(
            'Please sign in before using Time Travel Mode.',
            'يرجى تسجيل الدخول قبل استخدام وضع السفر عبر الزمن.',
          ),
        );
      }

      final response = await _auth.getOrGenerateTimeTravelImage(
        token: token,
        landmarkSlug: widget.landmarkSlug,
        landmarkName: widget.landmarkName,
        periodLabel: widget.periodLabel,
        historicalContext: widget.historicalContext,
      );

      if (response.statusCode != 200 && response.statusCode != 201) {
        final errorMessage = response.data is Map
            ? response.data['error']?.toString()
            : null;

        throw Exception(
          errorMessage ??
              _t(
                'Could not generate the historical reconstruction.',
                'تعذر إنشاء إعادة التصور التاريخية.',
              ),
        );
      }

      if (response.data is! Map) {
        throw Exception(
          _t(
            'The server returned an invalid response.',
            'أعاد الخادم استجابة غير صالحة.',
          ),
        );
      }

      final responseData =
          Map<String, dynamic>.from(response.data as Map);
      final rawTimeTravel = responseData['timeTravel'];

      if (rawTimeTravel is! Map) {
        throw Exception(
          _t(
            'The image information is missing.',
            'معلومات الصورة غير موجودة.',
          ),
        );
      }

      final timeTravel =
          Map<String, dynamic>.from(rawTimeTravel);

      final imageUrl =
          (timeTravel['imageUrl'] ?? '').toString().trim();

      if (imageUrl.isEmpty) {
        throw Exception(
          _t(
            'The generated image URL is empty.',
            'رابط الصورة المولدة فارغ.',
          ),
        );
      }

      if (!mounted) return;

      setState(() {
        _historicalImageUrl = imageUrl;
        _source = (responseData['source'] ?? '').toString();
        _disclaimer =
            (timeTravel['disclaimer'] ?? '').toString();
        _disclaimerAr =
            (timeTravel['disclaimerAr'] ?? '').toString();
        _loading = false;
      });

      _animationController.forward(from: 0);
      _startTypingStory();
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error =
            error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _startTypingStory() {
    _typingTimer?.cancel();

    final story = _t(
      'Imagine standing at ${widget.landmarkName} during the ${widget.periodLabel}. This educational reconstruction lets you compare the landmark in the past with its appearance today.',
      'تخيّل أنك تقف أمام ${widget.landmarkName} خلال ${widget.periodLabel}. تتيح لك إعادة التصور التعليمية هذه مقارنة المعلم في الماضي مع شكله اليوم.',
    );

    setState(() {
      _visibleStory = '';
    });

    var index = 0;
    _typingTimer = Timer.periodic(
      const Duration(milliseconds: 24),
      (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        if (index >= story.length) {
          timer.cancel();
          return;
        }

        index += 1;
        setState(() {
          _visibleStory = story.substring(0, index);
        });
      },
    );
  }

  void _updateComparison(double localX, double width) {
    if (width <= 0) return;

    setState(() {
      _comparisonPosition =
          (localX / width).clamp(0.04, 0.96);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _t(
            'Time Travel Mode',
            'وضع السفر عبر الزمن',
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _loading
            ? _loadingView()
            : _error != null
                ? _errorView()
                : FadeTransition(
                    opacity: _fadeAnimation,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(
                        16,
                        16,
                        16,
                        28,
                      ),
                      children: [
                        _introCard(colors),
                        const SizedBox(height: 18),
                        _comparisonWidget(),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                widget.landmarkName,
                                style: theme
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            if (_source != null)
                              _sourceChip(colors),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.periodLabel,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (_visibleStory.isNotEmpty) ...[
                          _storyCard(colors),
                          const SizedBox(height: 16),
                        ],
                        _disclaimerCard(colors),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _loadingView() {
    return StatefulBuilder(
      builder: (context, setLocalState) {
        Future.delayed(const Duration(milliseconds: 650), () {
          if (!mounted || !_loading) return;
          if (_portalIndex < _portalYears.length - 1) {
            _portalIndex += 1;
            setLocalState(() {});
          }
        });

        final year = _portalYears[_portalIndex];

        return Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      colors: [
                        Color(0xFFA78BFA),
                        Color(0xFF7C3AED),
                        Color(0xFF4C1D95),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF7C3AED)
                            .withValues(alpha: 0.45),
                        blurRadius: 30,
                        spreadRadius: 6,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.history_edu_rounded,
                    color: Colors.white,
                    size: 56,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  _t(
                    'Opening the time portal…',
                    'جاري فتح بوابة الزمن…',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 18),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  child: Text(
                    year,
                    key: ValueKey<String>(year),
                    style: const TextStyle(
                      color: Color(0xFF7C3AED),
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const SizedBox(
                  width: 240,
                  child: LinearProgressIndicator(minHeight: 8),
                ),
                const SizedBox(height: 18),
                Text(
                  _t(
                    'Preparing the historical reconstruction…',
                    'جاري تجهيز إعادة التصور التاريخية…',
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 68,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 16),
            Text(
              _error ?? '',
              textAlign: TextAlign.center,
              style: const TextStyle(height: 1.5),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _loadHistoricalImage,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(
                _t('Try again', 'حاول مرة أخرى'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _introCard(ColorScheme colors) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF7C3AED)
                .withValues(alpha: 0.18),
            colors.primary.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFF7C3AED)
              .withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: Color(0xFF7C3AED),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.compare_rounded,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t(
                    'Then & Now',
                    'قديمًا والآن',
                  ),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _t(
                    'Drag the divider to compare the present landmark with its AI historical reconstruction.',
                    'اسحب الفاصل لمقارنة المعلم الحالي بإعادة تصوره التاريخية بالذكاء الاصطناعي.',
                  ),
                  style: const TextStyle(height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _comparisonWidget() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final historicalWidth =
            width * _comparisonPosition;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => _updateComparison(
            details.localPosition.dx,
            width,
          ),
          onHorizontalDragUpdate: (details) =>
              _updateComparison(
            details.localPosition.dx,
            width,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    widget.currentImageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        _imageError(),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ClipRect(
                      child: SizedBox(
                        width: historicalWidth,
                        height: double.infinity,
                        child: OverflowBox(
                          alignment: Alignment.centerLeft,
                          minWidth: width,
                          maxWidth: width,
                          child: Image.network(
                            _historicalImageUrl!,
                            width: width,
                            height: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                _imageError(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black38,
                          Colors.transparent,
                          Colors.black38,
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: historicalWidth - 1.5,
                    top: 0,
                    bottom: 0,
                    child: Container(
                      width: 3,
                      color: Colors.white,
                    ),
                  ),
                  Positioned(
                    left: historicalWidth - 24,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFF7C3AED),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: 3,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black38,
                              blurRadius: 12,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.compare_arrows_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    left: 14,
                    child: _imageLabel(
                      _t('THEN', 'قديمًا'),
                      Icons.history_rounded,
                    ),
                  ),
                  Positioned(
                    top: 14,
                    right: 14,
                    child: _imageLabel(
                      _t('NOW', 'الآن'),
                      Icons.today_rounded,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _storyCard(ColorScheme colors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_stories_rounded,
                color: Color(0xFF7C3AED),
              ),
              const SizedBox(width: 8),
              Text(
                _t('A glimpse into the past', 'لمحة من الماضي'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _visibleStory,
            style: const TextStyle(height: 1.55),
          ),
        ],
      ),
    );
  }

  Widget _imageLabel(String text, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sourceChip(ColorScheme colors) {
    final fromCache = _source == 'cache';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        fromCache
            ? _t('Saved reconstruction', 'صورة محفوظة')
            : _t('New reconstruction', 'صورة جديدة'),
        style: TextStyle(
          color: colors.primary,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _disclaimerCard(ColorScheme colors) {
    final text = widget.isArabic
        ? (_disclaimerAr?.trim().isNotEmpty == true
            ? _disclaimerAr!
            : 'إعادة تصور تعليمية مولدة بالذكاء الاصطناعي، وليست صورة تاريخية موثقة.')
        : (_disclaimer?.trim().isNotEmpty == true
            ? _disclaimer!
            : 'AI-generated educational reconstruction. It is not an authenticated historical photograph.');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: colors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(height: 1.45),
            ),
          ),
        ],
      ),
    );
  }

  Widget _imageError() {
    return Container(
      color: Colors.black12,
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.broken_image_outlined,
            size: 48,
          ),
          SizedBox(height: 8),
          Text('Image could not be loaded'),
        ],
      ),
    );
  }
}
