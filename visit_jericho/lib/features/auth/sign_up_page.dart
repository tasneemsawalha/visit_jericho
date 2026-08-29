import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/app_colors.dart';
import '../../core/app_palette.dart';
import '../../data/auth_service.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../../shared/role_config.dart';
import '../../shared/image_pick_helper.dart';
import '../../shared/local_image_preview.dart';
import '../../shared/pending_avatar_storage.dart';
import '../../shared/picked_image.dart';
import '../../shared/vendor_constants.dart';
import '../../data/signup_form_provider.dart';
import 'auth_locale.dart';

class SignUpPage extends ConsumerStatefulWidget {
  const SignUpPage({super.key});

  @override
  ConsumerState<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends ConsumerState<SignUpPage>
    with TickerProviderStateMixin {
  String _roleLabel(String role) {
    final en = kRoleLabelsEn[role] ?? role;
    final ar = kRoleLabelsAr[role] ?? role;
    return '$en | $ar';
  }

  static const List<String> _countries = [
    'Palestine',
    'Jordan',
    'Egypt',
    'Saudi Arabia',
    'United Arab Emirates',
    'Qatar',
    'Kuwait',
    'Bahrain',
    'Oman',
    'Iraq',
    'Lebanon',
    'Syria',
    'Turkey',
    'United States',
    'Canada',
    'United Kingdom',
    'Germany',
    'France',
    'Italy',
    'Spain'
  ];

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  final _auth = AuthService();
  List<Map<String, dynamic>> _interestCatalog = [];
  List<Map<String, dynamic>> _destinations = [];
  bool _destinationsLoading = true;
  String? _destinationsError;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _countryController = TextEditingController();
  final _cityController = TextEditingController();
  final _dateOfBirthController = TextEditingController();
  final _shopNameController = TextEditingController();
  final _shopDescriptionController = TextEditingController();
  final _guideLanguagesController = TextEditingController();
  final _guideExperienceController = TextEditingController();
  final _guideBioController = TextEditingController();
  bool _loading = false;
  PickedImage? _signupAvatar;
  PickedImage? _guideCertificate;

  bool get _isArabic => ref.read(authLanguageProvider) == AuthLanguage.ar;

  String _t(String en, String ar) => _isArabic ? ar : en;

  String _sanitizePhone(String raw) => raw.replaceAll(RegExp(r'\D'), '');

  @override
  void initState() {
    super.initState();
    _fadeController =
        AnimationController(duration: Duration(milliseconds: 600), vsync: this);
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _fadeController, curve: Curves.easeIn));
    _fadeController.forward();
    _loadInterestCatalog();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(signUpFormProvider.notifier).reset();
      _emailController.clear();
      _passwordController.clear();
      _confirmPasswordController.clear();
      _fullNameController.clear();
      _phoneController.clear();
      _countryController.clear();
      _cityController.clear();
      _dateOfBirthController.clear();
      _loadDestinations();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    _countryController.dispose();
    _cityController.dispose();
    _dateOfBirthController.dispose();
    _shopNameController.dispose();
    _shopDescriptionController.dispose();
    _guideLanguagesController.dispose();
    _guideExperienceController.dispose();
    _guideBioController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  void _handleNext(SignUpFormState state) {
    if (_canProceedToNextStep(state)) {
      _fadeController.reset();
      ref.read(signUpFormProvider.notifier).nextStep();
      _fadeController.forward();
    } else {
      _showSnackBar(
        _t('Please fill all required fields correctly',
            'يرجى تعبئة الحقول المطلوبة بشكل صحيح'),
        isError: true,
      );
    }
  }

  Future<void> _loadInterestCatalog() async {
    final resp = await _auth.getInterests();
    if (!mounted) return;
    if (resp.statusCode == 200 && resp.data is Map) {
      final data = Map<String, dynamic>.from(resp.data as Map);
      setState(() {
        _interestCatalog = (data['interests'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      });
    }
  }

  Future<void> _loadDestinations() async {
    setState(() {
      _destinationsLoading = true;
      _destinationsError = null;
    });

    try {
      final resp = await _auth.getDestinations();
      if (!mounted) return;

      if (resp.statusCode == 200 && resp.data is Map) {
        final data = Map<String, dynamic>.from(resp.data as Map);
        final items = (data['destinations'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .where((e) => e['is_active'] != false)
            .toList();

        setState(() {
          _destinations = items;
          _destinationsLoading = false;
        });

        if (items.length == 1) {
          final item = items.first;
          final slug = item['slug']?.toString() ?? '';
          final city = (_isArabic
                  ? item['title_ar']
                  : item['title_en'])
              ?.toString()
              .trim();
          if (slug.isNotEmpty && (city ?? '').isNotEmpty) {
            ref
                .read(signUpFormProvider.notifier)
                .setDestination(slug, city!);
            _cityController.text = city;
          }
        }
        return;
      }

      setState(() {
        _destinationsLoading = false;
        _destinationsError = _t(
          'Could not load available cities',
          'تعذر تحميل المدن المتاحة',
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _destinationsLoading = false;
        _destinationsError = _t(
          'Could not load available cities',
          'تعذر تحميل المدن المتاحة',
        );
      });
    }
  }

  void _handlePrevious() {
    _fadeController.reset();
    ref.read(signUpFormProvider.notifier).previousStep();
    _fadeController.forward();
  }

  Future<void> _handleSubmit(SignUpFormState state) async {
    setState(() => _loading = true);
    try {
final email = state.email.trim();
final password = state.password;
final fullName = state.fullName.trim();
final phone = _sanitizePhone(state.phone.trim());
final country = state.country.trim();
final city = state.city.trim();
final destinationSlug = state.destinationSlug.trim();
final dateOfBirth = state.dateOfBirth.trim();
      if (email.isEmpty || password.isEmpty) {
        _showSnackBar(
          _t('Email and password are required',
              'البريد الإلكتروني وكلمة المرور مطلوبان'),
          isError: true,
        );
        return;
      }

      final resolvedRole = state.role.trim().isEmpty ? 'visitor' : state.role;
debugPrint("EMAIL = $email");
debugPrint("PASSWORD LENGTH = ${password.length}");
      final resp = await _auth.signup(
        email,
        password,
        fullName: fullName,
        role: resolvedRole,
        phone: phone,
        country: country,
        city: city,
        destinationSlug: destinationSlug,
        dateOfBirth: dateOfBirth,
        shopName: state.shopName.trim(),
        shopType: state.shopType.trim(),
        shopDescription: state.shopDescription.trim(),
        vendorCommissionAccepted:
    state.vendorCommissionAccepted,
        guideLanguages: state.guideLanguages.trim(),
        guideExperienceYears:
            int.tryParse(state.guideExperience.trim()),
        guideBio: state.guideBio.trim(),
        guideCertificate:
            resolvedRole == 'guide' ? _guideCertificate : null,
      );
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final prefs = await SharedPreferences.getInstance();
        final roleDefaults = defaultPlanPrefsForRole(resolvedRole);
        await prefs.setString('pending_role', resolvedRole);
        await prefs.setString('pending_destination_slug', destinationSlug);
        await prefs.setString('pending_destination_city', city);
        await prefs.setString('pending_role_trip_type', roleDefaults['tripType']!);
        await prefs.setString('pending_role_pace', roleDefaults['pace']!);
        await prefs.setString('pending_role_duration', roleDefaults['duration']!);
        await prefs.setString('pending_role_budget', roleDefaults['budget']!);

        final interestSlugs = <String>{
          ...state.interestSlugs,
          ...defaultInterestSlugsForRole(resolvedRole),
        };
        if (interestSlugs.isNotEmpty) {
          await prefs.setStringList('pending_interest_slugs', interestSlugs.toList());
        }
        if (_signupAvatar != null) {
          await PendingAvatarStorage.save(_signupAvatar!);
        }
        ref.read(signUpFormProvider.notifier).reset();
        setState(() {
          _signupAvatar = null;
          _guideCertificate = null;
        });
        if (!mounted) return;
        await _showEmailConfirmationDialog(
          email,
          isGuideApplication: resolvedRole == 'guide',
        );
        if (!mounted) return;
        context.go('/signin');
} else {
  final rawMessage = resp.data is Map
      ? (resp.data['error'] ?? resp.data['message'] ?? '').toString()
      : '';



  final message = _buildSignupErrorMessage(
    resp.statusCode,
    resp.data,
  );

  _showSnackBar(message, isError: true);
}
    } catch (e) {
      _showSnackBar(
          _extractExceptionMessage(e) ??
              _t('Error connecting to the server',
                  'حدث خطأ أثناء الاتصال بالخادم'),
          isError: true);
    } finally {
      setState(() => _loading = false);
    }
  }

  String? _extractErrorMessage(dynamic data) {
    if (data is Map<String, dynamic>) {
      final message = data['msg'] ??
          data['error_description'] ??
          data['error'] ??
          data['message'];
      return message?.toString();
    }
    return null;
  }

  String _buildSignupErrorMessage(int? statusCode, dynamic data) {
    final code = _extractErrorCode(data)?.toLowerCase();
    final rawMessage = _extractErrorMessage(data)?.toLowerCase() ?? '';

    if (statusCode == 429 ||
        code == 'over_email_send_rate_limit' ||
        rawMessage.contains('rate limit') ||
        rawMessage.contains('too many')) {
      return 'We already sent a confirmation email recently. Please check your inbox or wait a few minutes before trying again.';
    }

    if (rawMessage.contains('email rate limit exceeded')) {
      return 'We already sent a confirmation email recently. Please check your inbox or wait a few minutes before trying again.';
    }

    if (code == 'user_already_exists' ||
        rawMessage.contains('already registered')) {
      return 'This email is already registered. Please sign in or use the password reset option.';
    }

    return _extractErrorMessage(data) ??
        _t('Sign up failed', 'فشلت عملية إنشاء الحساب');
  }

  String? _extractErrorCode(dynamic data) {
    if (data is Map<String, dynamic>) {
      final code = data['code'] ?? data['error_code'];
      return code?.toString();
    }
    return null;
  }

  Future<void> _showEmailConfirmationDialog(
    String email, {
    bool isGuideApplication = false,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final palette = dialogContext.palette;
        return AlertDialog(
          backgroundColor: palette.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            isGuideApplication
                ? _t('Guide application submitted',
                    'تم إرسال طلب المرشد السياحي')
                : _t('Account created successfully',
                    'تم إنشاء الحساب بنجاح'),
            style: Theme.of(dialogContext).textTheme.titleLarge,
          ),
          content: Text(
            isGuideApplication
                ? _t(
                    'We sent a confirmation email to $email.\n\nAfter confirming your email, your guide application will remain pending until an administrator reviews your certificate and information.',
                    'تم إرسال رسالة تأكيد إلى $email.\n\nبعد تأكيد البريد، سيبقى طلب المرشد قيد المراجعة حتى تتحقق الإدارة من الشهادة والبيانات.',
                  )
                : _t(
                    'We sent a confirmation email to $email.\n\nPlease verify your email first, then sign in.',
                    'تم إرسال رسالة تأكيد إلى $email.\n\nيرجى تأكيد البريد الإلكتروني أولًا ثم تسجيل الدخول.',
                  ),
            style: TextStyle(color: palette.textSecondary, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(_t('Continue to Sign In', 'المتابعة إلى تسجيل الدخول')),
            ),
          ],
        );
      },
    );
  }

  String? _extractExceptionMessage(Object error) {
    final text = error.toString();
    if (text.contains('DioException')) {
      return text.split('message:').length > 1
          ? text.split('message:').last.trim()
          : null;
    }
    return null;
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: isError ? AppColors.error : AppColors.accentDark,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final language = ref.watch(authLanguageProvider);
    final isArabic = language == AuthLanguage.ar;
    final state = ref.watch(signUpFormProvider);

    return Scaffold(
      backgroundColor: palette.background,
      body: Stack(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(gradient: palette.heroGradient),
          ),
          SafeArea(
            child: Directionality(
              textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  _buildProgressIndicator(state.currentStep),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                        child: FadeTransition(
                          opacity: _fadeAnimation,
                          child: Container(
                            padding: const EdgeInsets.all(28),
                            decoration: AppSurface.card(context,radius: 24),
                            child: _buildStepContent(state),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _buildBottomButtons(state),
                ],
              ),
            ),
          ),
          PositionedDirectional(
            top: 12,
            start: 8,
            child: IconButton(
              icon: Icon(Icons.arrow_back_ios_new_rounded,
                  color: palette.textPrimary, size: 20),
              onPressed: () {
                if (state.currentStep > 0) {
                  _handlePrevious();
                } else {
                  context.go('/signin');
                }
              },
            ),
          ),
          Positioned(
            top: 12,
            right: 16,
            child: const AppTopControls(compact: true),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressIndicator(int currentStep) {
    final palette = context.palette;
    const steps = 5;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
      child: Row(
        children: List.generate(
          steps,
          (i) => Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 4,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: i <= currentStep
                    ? palette.primary
                    : palette.border,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepContent(SignUpFormState state) {
    return KeyedSubtree(
      key: ValueKey('signup-step-${state.currentStep}'),
      child: _buildStepBody(state),
    );
  }

  Widget _buildStepBody(SignUpFormState state) {
    if (state.currentStep == 0) {
      return _buildEmailPasswordStep(state);
    }
    if (state.currentStep == 1) {
      return _buildProfileStep(state);
    }
    if (state.currentStep == 2) {
      return _buildDemographicsStep(state);
    }
    if (state.currentStep == 3) {
      return _buildInterestsStep(state);
    }
    if (state.currentStep == 4) {
      return _buildReviewStep(state);
    }
    return const SizedBox();
  }

  Widget _interestChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    const accent = Color(0xFF4FD1C5);
    final palette = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.28)
                : palette.surfaceMuted,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.7)
                  : palette.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : palette.textPrimary,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInterestsStep(SignUpFormState state) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _t('Your Interests', 'اهتماماتك'),
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _t('Pick what you enjoy — we will personalize plans for your selected city.',
              'اختر ما يهمك — سنخصص خطط أريحا لك.'),
          style: TextStyle(fontSize: 14, color: palette.textSecondary),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _interestCatalog.map((item) {
            final slug = item['slug']?.toString() ?? '';
            final label = _isArabic &&
                    (item['title_ar'] ?? '').toString().isNotEmpty
                ? item['title_ar'].toString()
                : item['title_en']?.toString() ?? slug;
            final selected = state.interestSlugs.contains(slug);
            return _interestChip(
              label: label,
              selected: selected,
              onTap: () =>
                  ref.read(signUpFormProvider.notifier).toggleInterest(slug),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildEmailPasswordStep(SignUpFormState state) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_t('Account Details', 'تفاصيل الحساب'),
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: palette.textPrimary)),
        SizedBox(height: 8),
        Text(
            _t('Let\'s start with your credentials',
                'لنبدأ ببيانات الدخول الخاصة بك'),
            style: TextStyle(fontSize: 14, color: palette.textSecondary)),
        SizedBox(height: 32),
        _buildTextField(
          controller: _emailController,
          onChanged: (v) => ref.read(signUpFormProvider.notifier).setEmail(v),
          label: _t('Email Address', 'البريد الإلكتروني'),
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
        ),
        SizedBox(height: 16),
        _buildTextField(
          controller: _passwordController,
          onChanged: (v) =>
              ref.read(signUpFormProvider.notifier).setPassword(v),
          label: _t('Password', 'كلمة المرور'),
          icon: Icons.lock_outline,
          isPassword: true,
        ),
        SizedBox(height: 12),
        _buildPasswordGuidance(state),
        SizedBox(height: 16),
        _buildTextField(
          controller: _confirmPasswordController,
          onChanged: (v) =>
              ref.read(signUpFormProvider.notifier).setConfirmPassword(v),
          label: _t('Confirm Password', 'تأكيد كلمة المرور'),
          icon: Icons.lock_outline,
          isPassword: true,
        ),
        SizedBox(height: 12),
        _buildPasswordMatchHint(state),
      ],
    );
  }

  Widget _buildProfileStep(SignUpFormState state) {
    final palette = context.palette;
    const accent = Color(0xFF4FD1C5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_t('Personal Info', 'المعلومات الشخصية'),
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: palette.textPrimary)),
        SizedBox(height: 8),
        Text(_t('Tell us a bit about yourself', 'أخبرنا قليلًا عنك'),
            style: TextStyle(fontSize: 14, color: palette.textSecondary)),
        SizedBox(height: 24),
        Center(
          child: Column(
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: _signupAvatar != null
                        ? LocalImagePreview.picked(
                            _signupAvatar!,
                            width: 96,
                            height: 96,
                          )
                        : Container(
                            width: 96,
                            height: 96,
                            color: accent.withValues(alpha: 0.12),
                            child: Icon(Icons.person_rounded,
                                size: 44, color: accent),
                          ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Material(
                      color: accent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _pickSignupAvatar,
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(Icons.camera_alt_rounded,
                              color: Colors.white, size: 18),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _t('Profile photo (optional)', 'صورة الملف الشخصي (اختياري)'),
                style: TextStyle(color: palette.textMuted, fontSize: 12),
              ),
              if (_signupAvatar != null) ...[
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => setState(() => _signupAvatar = null),
                  child: Text(_t('Remove photo', 'إزالة الصورة')),
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: 24),
        _buildTextField(
          controller: _fullNameController,
          onChanged: (v) =>
              ref.read(signUpFormProvider.notifier).setFullName(v),
          label: _t('Full Name', 'الاسم الكامل'),
          icon: Icons.person_outline,
        ),
        SizedBox(height: 16),
        _buildTextField(
          controller: _phoneController,
          onChanged: (v) =>
              ref.read(signUpFormProvider.notifier).setPhone(_sanitizePhone(v)),
          label: _t('Phone Number (Optional)', 'رقم الهاتف (اختياري)'),
          icon: Icons.phone_outlined,
          keyboardType: TextInputType.phone,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
      ],
    );
  }

  Widget _buildDemographicsStep(SignUpFormState state) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_t('Demographics', 'البيانات العامة'),
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: palette.textPrimary)),
        SizedBox(height: 8),
        Text(_t('Help us tailor your experience', 'ساعدنا بتخصيص تجربتك'),
            style: TextStyle(fontSize: 14, color: palette.textSecondary)),
        SizedBox(height: 32),
        _buildCountryPicker(state),
        SizedBox(height: 16),
        _buildDestinationPicker(state),
        SizedBox(height: 16),
        _buildRoleSelector(state),
        if (state.role == 'vendor') ...[
          const SizedBox(height: 16),
          _buildVendorSignupFields(state),
        ],
        if (state.role == 'guide') ...[
          const SizedBox(height: 16),
          _buildGuideSignupFields(state),
        ],
        SizedBox(height: 16),
        _buildDateOfBirthPicker(state),
      ],
    );
  }

  Widget _buildDestinationPicker(SignUpFormState state) {
    final palette = context.palette;

    if (_destinationsLoading) {
      return Container(
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          border: Border.all(color: palette.border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(Icons.location_city, color: palette.textMuted, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _t('Loading available cities...', 'جاري تحميل المدن المتاحة...'),
                style: TextStyle(color: palette.textSecondary),
              ),
            ),
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ),
      );
    }

    if (_destinationsError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.error.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              _destinationsError!,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loadDestinations,
            icon: const Icon(Icons.refresh),
            label: Text(_t('Try again', 'إعادة المحاولة')),
          ),
        ],
      );
    }

    return DropdownButtonFormField<String>(
      value: state.destinationSlug.isEmpty ? null : state.destinationSlug,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: _t('Destination city', 'مدينة الوجهة'),
        prefixIcon: Icon(
          Icons.location_city,
          color: palette.textMuted,
          size: 20,
        ),
      ),
      hint: Text(_t('Choose a city', 'اختر مدينة')),
      items: _destinations.map((item) {
        final slug = item['slug']?.toString() ?? '';
        final english = item['title_en']?.toString() ?? slug;
        final arabic = item['title_ar']?.toString() ?? english;
        final country = (_isArabic
                ? item['country_ar']
                : item['country_en'])
            ?.toString();
        final title = _isArabic ? arabic : english;
        final label = (country ?? '').trim().isEmpty
            ? title
            : '$title — $country';
        return DropdownMenuItem<String>(
          value: slug,
          child: Text(label, overflow: TextOverflow.ellipsis),
        );
      }).toList(),
      onChanged: (slug) {
        if (slug == null) return;
        final item = _destinations.firstWhere(
          (entry) => entry['slug']?.toString() == slug,
          orElse: () => <String, dynamic>{},
        );
        final city = (_isArabic ? item['title_ar'] : item['title_en'])
                ?.toString()
                .trim() ??
            '';
        ref
            .read(signUpFormProvider.notifier)
            .setDestination(slug, city);
        _cityController.text = city;
      },
    );
  }

  Widget _buildRoleSelector(SignUpFormState state) {
    final palette = context.palette;
    const roles = kSignupRoles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_t('User Type', 'نوع المستخدم'),
            style: TextStyle(fontSize: 16, color: palette.textSecondary)),
        SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: palette.textPrimary.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.textPrimary.withValues(alpha: 0.08)),
          ),
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: DropdownButton<String>(
            value: state.role,
            dropdownColor: palette.surface,
            isExpanded: true,
            underline: SizedBox.shrink(),
            iconEnabledColor: palette.textSecondary,
            items: roles
                .map((r) => DropdownMenuItem(
                    value: r,
                    child: Text(_roleLabel(r),
                        style: TextStyle(color: palette.textPrimary))))
                .toList(),
            onChanged: (v) {
              if (v != null) ref.read(signUpFormProvider.notifier).setRole(v);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildVendorSignupFields(SignUpFormState state) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _t('Shop details', 'تفاصيل المحل'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        _buildTextField(
          controller: _shopNameController,
          onChanged: (v) => ref.read(signUpFormProvider.notifier).setShopName(v),
          label: _t('Shop name', 'اسم المحل'),
          icon: Icons.storefront_outlined,
        ),
        const SizedBox(height: 12),
        Text(_t('Shop type', 'نوع النشاط'),
            style: TextStyle(fontSize: 14, color: palette.textSecondary)),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: palette.textPrimary.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.textPrimary.withValues(alpha: 0.08)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: DropdownButton<String>(
            value: kVendorShopTypes.contains(state.shopType)
                ? state.shopType
                : 'other',
            dropdownColor: palette.surface,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            items: kVendorShopTypes
                .map(
                  (type) => DropdownMenuItem(
                    value: type,
                    child: Text(
                      vendorShopTypeLabel(type, _isArabic),
                      style: TextStyle(color: palette.textPrimary),
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) {
                ref.read(signUpFormProvider.notifier).setShopType(v);
              }
            },
          ),
        ),
        const SizedBox(height: 12),
        _buildTextField(
          controller: _shopDescriptionController,
          onChanged: (v) =>
              ref.read(signUpFormProvider.notifier).setShopDescription(v),
          label: _t('Short description (optional)', 'وصف مختصر (اختياري)'),
          icon: Icons.notes_rounded,
        ),


        const SizedBox(height: 16),

Container(
  padding: const EdgeInsets.all(12),
  decoration: BoxDecoration(
    color: palette.primary.withValues(
      alpha: 0.06,
    ),
    borderRadius: BorderRadius.circular(12),
    border: Border.all(
      color: state.vendorCommissionAccepted
          ? palette.primary
          : palette.borderLight,
    ),
  ),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Checkbox(
        value: state.vendorCommissionAccepted,
        activeColor: palette.primary,
        onChanged: (value) {
          ref
              .read(signUpFormProvider.notifier)
              .setVendorCommissionAccepted(
                value ?? false,
              );
        },
      ),

      const SizedBox(width: 8),

      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(
            top: 10,
          ),
          child: Text(
            _t(
              'I agree that the platform will deduct a 10% '
              'admin commission from the shop net sales after '
              'refunds. The commission starts after the shop '
              'is approved by the admin.',
              'أوافق على خصم عمولة إدارية بنسبة 10% لصالح '
              'المنصة من صافي مبيعات المحل بعد طرح '
              'المبالغ المستردة. يبدأ تطبيق العمولة بعد '
              'اعتماد المحل من الإدارة.',
            ),
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ),
      ),
    ],
  ),
),
      ],
    );
  }


  Widget _buildGuideSignupFields(SignUpFormState state) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _t('Guide application', 'طلب المرشد السياحي'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _t(
            'Your account stays as a visitor until admin approval.',
            'سيبقى حسابك كزائر حتى موافقة الإدارة.',
          ),
          style: TextStyle(fontSize: 12, color: palette.textMuted),
        ),
        const SizedBox(height: 12),
        _buildTextField(
          controller: _guideLanguagesController,
          onChanged: (v) =>
              ref.read(signUpFormProvider.notifier).setGuideLanguages(v),
          label: _t(
            'Languages (for example: Arabic, English)',
            'اللغات (مثال: العربية، الإنجليزية)',
          ),
          icon: Icons.translate_rounded,
        ),
        const SizedBox(height: 12),
        _buildTextField(
          controller: _guideExperienceController,
          onChanged: (v) =>
              ref.read(signUpFormProvider.notifier).setGuideExperience(v),
          label: _t('Years of experience', 'سنوات الخبرة'),
          icon: Icons.work_history_outlined,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        const SizedBox(height: 12),
        _buildTextField(
          controller: _guideBioController,
          onChanged: (v) =>
              ref.read(signUpFormProvider.notifier).setGuideBio(v),
          label: _t('Short professional bio', 'نبذة مهنية قصيرة'),
          icon: Icons.notes_rounded,
          maxLines: 3,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _pickGuideCertificate,
          icon: const Icon(Icons.upload_file_rounded),
          label: Text(
            _guideCertificate == null
                ? _t('Upload certificate image', 'رفع صورة الشهادة')
                : _guideCertificate!.name,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _t(
            'Required. Upload a clear photo of the university certificate.',
            'مطلوب. ارفعي صورة واضحة عن الشهادة الجامعية.',
          ),
          style: TextStyle(fontSize: 11, color: palette.textMuted),
        ),
        if (_guideCertificate != null)
          TextButton(
            onPressed: () => setState(() => _guideCertificate = null),
            child: Text(_t('Remove certificate', 'إزالة الشهادة')),
          ),
      ],
    );
  }

  Widget _buildReviewStep(SignUpFormState state) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_t('Review Info', 'مراجعة البيانات'),
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: palette.textPrimary)),
        SizedBox(height: 8),
        Text(
            _t('Make sure everything looks correct',
                'تأكد أن جميع البيانات صحيحة'),
            style: TextStyle(fontSize: 14, color: palette.textSecondary)),
        SizedBox(height: 32),
        _buildReviewRow(_t('Email', 'البريد الإلكتروني'), state.email),
        _buildReviewRow(_t('Name', 'الاسم'), state.fullName),
        if (_signupAvatar != null)
          _buildReviewRow(
              _t('Profile photo', 'صورة الملف'), _t('Added', 'مضافة')),
        _buildReviewRow(_t('Phone', 'الهاتف'),
            state.phone.isNotEmpty ? state.phone : _t('N/A', 'غير متوفر')),
        _buildReviewRow(_t('Country', 'الدولة'), state.country),
        _buildReviewRow(_t('Selected city', 'المدينة المختارة'), state.city),
        _buildReviewRow(_t('Account Type', 'نوع الحساب'),
            _roleLabel(state.role)),
        if (state.role == 'guide') ...[
          _buildReviewRow(
              _t('Languages', 'اللغات'), state.guideLanguages),
          _buildReviewRow(
              _t('Experience', 'الخبرة'),
              _t('${state.guideExperience} years',
                  '${state.guideExperience} سنوات')),
          _buildReviewRow(_t('Bio', 'النبذة'), state.guideBio),
          _buildReviewRow(
            _t('Certificate', 'الشهادة'),
            _guideCertificate?.name ?? _t('Not added', 'غير مضافة'),
          ),
        ],
        if (state.role == 'vendor') ...[
          _buildReviewRow(_t('Shop name', 'اسم المحل'), state.shopName),
          _buildReviewRow(
            _t('Shop type', 'نوع النشاط'),
            vendorShopTypeLabel(state.shopType, _isArabic),
          ),
          if (state.shopDescription.isNotEmpty)
            _buildReviewRow(
                _t('Shop description', 'وصف المحل'), state.shopDescription),


                _buildReviewRow(
  _t(
    'Admin commission',
    'عمولة الإدارة',
  ),
  state.vendorCommissionAccepted
      ? _t(
          'Accepted — 10%',
          'تمت الموافقة — 10%',
        )
      : _t(
          'Not accepted',
          'لم تتم الموافقة',
        ),
),
        ],
        _buildReviewRow(
            _t('DOB', 'تاريخ الميلاد'),
            state.dateOfBirth.isNotEmpty
                ? state.dateOfBirth
                : _t('N/A', 'غير متوفر')),
      ],
    );
  }

  Widget _buildPasswordGuidance(SignUpFormState state) {
    final palette = context.palette;
    final hasLength = state.password.length >= 8;
    final hasUppercase = RegExp(r'[A-Z]').hasMatch(state.password);
    final hasLowercase = RegExp(r'[a-z]').hasMatch(state.password);
    final hasNumber = RegExp(r'[0-9]').hasMatch(state.password);
    final hasSpecial =
        RegExp(r'[!@#\$%^&*(),.?":{}|<>]').hasMatch(state.password);

    final score = [hasLength, hasUppercase, hasLowercase, hasNumber, hasSpecial]
        .where((value) => value)
        .length;
    final strengthLabel = _passwordStrengthLabel(score);
    final strengthColor = _passwordStrengthColor(score);
    final strengthProgress = score / 5;
    final summaryItems = <MapEntry<String, bool>>[
      MapEntry(_t('8+ chars', '8+ أحرف'), hasLength),
      MapEntry(_t('Uppercase', 'حرف كبير'), hasUppercase),
      MapEntry(_t('Number', 'رقم'), hasNumber),
      MapEntry(_t('Special', 'رمز خاص'), hasSpecial),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              _t('Password Strength', 'قوة كلمة المرور'),
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: _t(
                'Use 8+ chars, uppercase, number, and special character.',
                'استخدم 8 أحرف أو أكثر، حرفًا كبيرًا، رقمًا، ورمزًا خاصًا.',
              ),
              child: Icon(
                Icons.info_outline_rounded,
                size: 15,
                color: palette.textMuted,
              ),
            ),
            const Spacer(),
            Text(
              strengthLabel,
              style: TextStyle(
                color: strengthColor,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            minHeight: 5,
            value: strengthProgress,
            backgroundColor: palette.borderLight,
            valueColor: AlwaysStoppedAnimation<Color>(strengthColor),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          children: summaryItems
              .map(
                (item) => Text(
                  '${item.value ? '✓' : '○'} ${item.key}',
                  style: TextStyle(
                    color: item.value ? AppColors.success : palette.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  String _passwordStrengthLabel(int score) {
    switch (score) {
      case 0:
      case 1:
        return _t('Weak', 'ضعيفة');
      case 2:
      case 3:
        return _t('Medium', 'متوسطة');
      case 4:
        return _t('Strong', 'قوية');
      case 5:
        return _t('Very Strong', 'قوية جدًا');
      default:
        return _t('Weak', 'ضعيفة');
    }
  }

  Color _passwordStrengthColor(int score) {
    switch (score) {
      case 0:
      case 1:
        return Colors.redAccent;
      case 2:
      case 3:
        return Colors.orangeAccent;
      case 4:
        return Colors.lightGreenAccent;
      case 5:
        return Colors.greenAccent;
      default:
        return Colors.redAccent;
    }
  }

  Widget _buildPasswordMatchHint(SignUpFormState state) {
    final palette = context.palette;
    final matches = state.confirmPassword.isNotEmpty &&
        state.password == state.confirmPassword;
    final hasTyped = state.confirmPassword.isNotEmpty;

    return Row(
      children: [
        Icon(
          hasTyped
              ? (matches ? Icons.check_circle : Icons.error_outline)
              : Icons.info_outline,
          size: 16,
          color: hasTyped
              ? (matches ? Colors.greenAccent : Colors.orangeAccent)
              : palette.textMuted,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            hasTyped
                ? (matches
                    ? _t('Passwords match', 'كلمتا المرور متطابقتان')
                    : _t('Passwords do not match yet',
                        'كلمتا المرور غير متطابقتين بعد'))
                : _t('Re-enter your password to confirm it',
                    'أعد إدخال كلمة المرور للتأكيد'),
            style: TextStyle(
              color: hasTyped
                  ? (matches ? Colors.greenAccent : Colors.orangeAccent)
                  : palette.textMuted,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCountryPicker(SignUpFormState state) {
    return GestureDetector(
      onTap: () => _showCountryPicker(state),
      child: AbsorbPointer(
        child: _buildTextField(
          controller: _countryController,
          onChanged: (v) => ref.read(signUpFormProvider.notifier).setCountry(v),
          label: _t('Country', 'الدولة'),
          icon: Icons.public,
        ),
      ),
    );
  }

  Widget _buildDateOfBirthPicker(SignUpFormState state) {
    return GestureDetector(
      onTap: () => _pickDateOfBirth(state),
      child: AbsorbPointer(
        child: _buildTextField(
          controller: _dateOfBirthController,
          onChanged: (v) =>
              ref.read(signUpFormProvider.notifier).setDateOfBirth(v),
          label: _t('Date of Birth', 'تاريخ الميلاد'),
          icon: Icons.calendar_today,
          keyboardType: TextInputType.datetime,
        ),
      ),
    );
  }

  Future<void> _pickDateOfBirth(SignUpFormState state) async {
    final now = DateTime.now();
    final initial = _parseDate(state.dateOfBirth) ??
        DateTime(now.year - 20, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: _t('Select your date of birth', 'اختر تاريخ ميلادك'),
      confirmText: _t('Select', 'اختيار'),
      cancelText: _t('Cancel', 'إلغاء'),
    );

    if (picked == null || !mounted) return;

    final formatted = _formatDate(picked);
    _dateOfBirthController.text = formatted;
    ref.read(signUpFormProvider.notifier).setDateOfBirth(formatted);
  }

  Future<void> _showCountryPicker(SignUpFormState state) async {
    final sheetPalette = context.palette;
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: sheetPalette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        final searchController = TextEditingController();
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.82,
          minChildSize: 0.45,
          maxChildSize: 0.95,
          builder: (context, scrollController) {
            return StatefulBuilder(
              builder: (context, setSheetState) {
                final query = searchController.text.trim().toLowerCase();
                final filtered = _countries.where((country) {
                  return query.isEmpty || country.toLowerCase().contains(query);
                }).toList();

                return Padding(
                  padding: EdgeInsets.only(
                    left: 20,
                    right: 20,
                    top: 12,
                    bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 48,
                          height: 5,
                          decoration: BoxDecoration(
                            color: palette.border,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      SizedBox(height: 18),
                      Text(_t('Select Country', 'اختر الدولة'),
                          style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w700)),
                      SizedBox(height: 12),
                      TextField(
                        controller: searchController,
                        onChanged: (_) => setSheetState(() {}),
                        style: TextStyle(color: palette.textPrimary),
                        decoration: InputDecoration(
                          hintText: _t('Search country', 'ابحث عن دولة'),
                          hintStyle: TextStyle(color: palette.textMuted),
                          prefixIcon: Icon(Icons.search, color: palette.textSecondary),
                          filled: true,
                          fillColor: palette.surfaceMuted,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      SizedBox(height: 12),
                      Expanded(
                        child: ListView.separated(
                          controller: scrollController,
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => Divider(
                              color: palette.borderLight,
                              height: 1),
                          itemBuilder: (context, index) {
                            final country = filtered[index];
                            final isSelected = country == state.country;
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(country,
                                  style: TextStyle(color: palette.textPrimary)),
                              trailing: isSelected
                                  ? Icon(Icons.check_circle,
                                      color: Colors.greenAccent)
                                  : null,
                              onTap: () => Navigator.of(context).pop(country),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );

    if (selected == null || !mounted) return;
    _countryController.text = selected;
    ref.read(signUpFormProvider.notifier).setCountry(selected);
  }

  DateTime? _parseDate(String value) {
    if (value.trim().isEmpty) return null;
    try {
      return DateTime.parse(value);
    } catch (_) {
      final parts = value.split('-');
      if (parts.length == 3) {
        final year = int.tryParse(parts[0]);
        final month = int.tryParse(parts[1]);
        final day = int.tryParse(parts[2]);
        if (year != null && month != null && day != null) {
          return DateTime(year, month, day);
        }
      }
      return null;
    }
  }

  String _formatDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  Widget _buildReviewRow(String label, String value) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: palette.textMuted, fontSize: 12)),
          SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w500)),
          Divider(color: palette.border),
        ],
      ),
    );
  }

  Future<void> _pickSignupAvatar() async {
    final images = await ImagePickHelper.pickPickedImages(maxCount: 1);
    if (images.isEmpty || !mounted) return;
    setState(() => _signupAvatar = images.first);
  }

  Future<void> _pickGuideCertificate() async {
    final images = await ImagePickHelper.pickPickedImages(maxCount: 1);
    if (images.isEmpty || !mounted) return;
    setState(() => _guideCertificate = images.first);
  }

  Widget _buildTextField({
    required String label,
    required IconData icon,
    required TextEditingController controller,
    Function(String)? onChanged,
    bool isPassword = false,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    int maxLines = 1,
  }) {
    final palette = context.palette;
    return TextFormField(
      controller: controller,
      onChanged: onChanged,
      obscureText: isPassword,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      maxLines: isPassword ? 1 : maxLines,
      style: TextStyle(color: palette.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: palette.textMuted, size: 20),
      ),
    );
  }

  Widget _buildBottomButtons(SignUpFormState state) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed: _loading
              ? null
              : () => state.currentStep == 4
                  ? _handleSubmit(state)
                  : _handleNext(state),
          child: _loading
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: palette.textPrimary,
                  ),
                )
              : Text(
                  state.currentStep == 4
                      ? _t('Create Account', 'إنشاء حساب')
                      : _t('Next Step', 'التالي'),
                ),
        ),
      ),
    );
  }

  bool _canProceedToNextStep(SignUpFormState state) {
    switch (state.currentStep) {
      case 0:
        return state.email.isNotEmpty &&
            state.email.contains('@') &&
            state.password.length >= 6 &&
            state.password == state.confirmPassword;
      case 1:
        return state.fullName.isNotEmpty;
      case 2:
        if (state.role == 'vendor') {
  return state.country.isNotEmpty &&
      state.destinationSlug.isNotEmpty &&
      state.shopName.trim().isNotEmpty &&
      state.vendorCommissionAccepted;
}
        if (state.role == 'guide') {
          return state.country.isNotEmpty &&
              state.destinationSlug.isNotEmpty &&
              state.guideLanguages.trim().isNotEmpty &&
              int.tryParse(state.guideExperience.trim()) != null &&
              state.guideBio.trim().isNotEmpty &&
              _guideCertificate != null;
        }
        return state.country.isNotEmpty && state.destinationSlug.isNotEmpty;
      case 3:
      case 4:
        return true;
      default:
        return false;
    }
  }
}
