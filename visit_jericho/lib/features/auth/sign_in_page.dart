import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_colors.dart';
import '../../core/app_palette.dart';
import '../../data/auth_service.dart';
import '../../shared/auth_layout.dart';
import '../../shared/navigation_helpers.dart';
import '../../shared/pending_avatar_storage.dart';
import '../../shared/role_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_locale.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage>
    with SingleTickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _auth = AuthService();
  bool _loading = false;
  bool _obscurePassword = true;

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  bool get _isArabic => ref.read(authLanguageProvider) == AuthLanguage.ar;

  String _t(String en, String ar) => _isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    _animController =
        AnimationController(duration: Duration(milliseconds: 800), vsync: this);
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _animController, curve: Curves.easeIn));
    _slideAnimation = Tween<Offset>(begin: Offset(0, 0.1), end: Offset.zero)
        .animate(CurvedAnimation(
            parent: _animController, curve: Curves.easeOutCubic));

    _animController.forward();
  }

  void _signin() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      _showSnackBar(
          _t('Please enter email and password',
              'الرجاء إدخال البريد الإلكتروني وكلمة المرور'),
          isError: true);
      return;
    }

    setState(() => _loading = true);
    try {
      final resp =
          await _auth.signin(_emailController.text, _passwordController.text);
      if (resp.statusCode == 200) {
        final access = _extractAccessToken(resp.data);
        if (access != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('access_token', access);
          final refresh = _extractRefreshToken(resp.data);
          if (refresh != null) {
            await prefs.setString('refresh_token', refresh);
          }


          try {
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android) {
    final fcmToken =
        await FirebaseMessaging.instance.getToken();

    if (fcmToken != null && fcmToken.isNotEmpty) {
      final deviceResp =
          await _auth.registerNotificationDevice(
        access,
        fcmToken,
      );

      debugPrint(
        'FCM device registration status: '
        '${deviceResp.statusCode}',
      );

      debugPrint(
        'FCM device registration response: '
        '${deviceResp.data}',
      );
    }
  }
} catch (e) {
  debugPrint(
    'FCM device registration failed: $e',
  );
}
          final pendingAvatar = await PendingAvatarStorage.load();
          if (pendingAvatar != null) {
            try {
              final avatarResp =
                  await _auth.uploadAvatar(access, pendingAvatar);
              if (avatarResp.statusCode == 200 || avatarResp.statusCode == 201) {
                await PendingAvatarStorage.clear();
              }
            } catch (_) {
              // Keep pending avatar for a later sign-in attempt.
            }
          }
          // fetch user metadata to decide route
          try {
            String role = 'visitor';
            final profileResp = await _auth.getProfile(access);
            if (profileResp.statusCode == 200 && profileResp.data is Map) {
              final data = Map<String, dynamic>.from(profileResp.data as Map);
              final profile = data['profile'] as Map<String, dynamic>?;
              role = (profile?['role'] ?? role).toString();
            } else {
              final userResp = await _auth.getUser(access);
              role = (userResp.data?['raw_user_meta_data']?['role'] ??
                      userResp.data?['user_metadata']?['role'])
                  ?.toString() ??
                  'visitor';
            }
            _showSnackBar(_t('Welcome back! 🎉', 'أهلًا بعودتك! 🎉'));
            if (!mounted) return;
            context.go(homeRouteForRole(role));
          } catch (e) {
            _showSnackBar(
                _t('Signed in but failed to fetch profile',
                    'تم تسجيل الدخول لكن تعذر جلب الملف الشخصي'),
                isError: true);
            if (mounted) context.go('/home');
          }
        } else {
          _showSnackBar(
            _t('Signed in, but the session token was missing. Please try again.',
                'تم تسجيل الدخول ولكن رمز الجلسة مفقود. حاول مرة أخرى.'),
            isError: true,
          );
        }
      } else if (resp.statusCode == 403 ||
          _extractErrorCode(resp.data) == 'email_not_confirmed') {
        _showSnackBar(
          _t('Your email is not confirmed yet. Please verify from your inbox first.',
              'بريدك الإلكتروني غير مؤكد بعد. يرجى التأكيد من صندوق الوارد أولًا.'),
          isError: true,
        );
      } else {
        final message = _extractErrorMessage(resp.data) ??
            _t('Invalid credentials', 'بيانات الدخول غير صحيحة');
        _showSnackBar(message, isError: true);
      }
    } catch (e) {
      _showSnackBar(
          _extractExceptionMessage(e) ??
              _t('Network error occurred.', 'حدث خطأ في الشبكة.'),
          isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _requestPasswordReset() async {
    final emailController = TextEditingController(text: _emailController.text);

    final shouldSend = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final palette = dialogContext.palette;
        return AlertDialog(
          backgroundColor: palette.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            _t('Reset your password', 'إعادة تعيين كلمة المرور'),
            style: Theme.of(dialogContext).textTheme.titleLarge,
          ),
          content: TextField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: _t('Email Address', 'البريد الإلكتروني'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(_t('Cancel', 'إلغاء')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(_t('Send Reset Link', 'إرسال رابط الاستعادة')),
            ),
          ],
        );
      },
    );

    if (shouldSend != true) return;

    final email = emailController.text.trim();
    if (email.isEmpty) {
      _showSnackBar(
          _t('Please enter your email address',
              'الرجاء إدخال بريدك الإلكتروني'),
          isError: true);
      return;
    }

    try {
      final resp = await _auth.forgotPassword(email);
      if (resp.statusCode == 200) {
        _showSnackBar(
          _t('If this email exists, a reset link has been sent. Check your inbox and spam folder.',
              'إذا كان البريد موجودًا، تم إرسال رابط الاستعادة. تفقد الوارد والرسائل غير المرغوبة.'),
        );
      } else {
        _showSnackBar(
          _extractErrorMessage(resp.data) ??
              _t('Could not send reset email',
                  'تعذر إرسال رسالة استعادة كلمة المرور'),
          isError: true,
        );
      }
    } catch (e) {
      _showSnackBar(
          _extractExceptionMessage(e) ??
              _t('Network error occurred.', 'حدث خطأ في الشبكة.'),
          isError: true);
    } finally {
      emailController.dispose();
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

  String? _extractErrorCode(dynamic data) {
    if (data is Map<String, dynamic>) {
      final code = data['code'] ?? data['error_code'];
      return code?.toString();
    }
    return null;
  }

  String? _extractAccessToken(dynamic data) {
    if (data is Map<String, dynamic>) {
      final session = data['session'];
      if (session is Map<String, dynamic>) {
        final token = session['access_token'] ?? session['accessToken'];
        if (token != null) return token.toString();
      }
      final token = data['access_token'] ?? data['accessToken'];
      if (token != null) return token.toString();
    }
    return null;
  }

  String? _extractRefreshToken(dynamic data) {
    if (data is Map<String, dynamic>) {
      final session = data['session'];
      if (session is Map<String, dynamic>) {
        final token = session['refresh_token'] ?? session['refreshToken'];
        if (token != null) return token.toString();
      }
      final token = data['refresh_token'] ?? data['refreshToken'];
      if (token != null) return token.toString();
    }
    return null;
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final language = ref.watch(authLanguageProvider);
    final isArabic = language == AuthLanguage.ar;

    return AuthLayout(
      title: _t('Welcome Back', 'أهلًا بعودتك'),
      subtitle: _t('Sign in to continue your journey', 'سجّل الدخول للمتابعة'),
      icon: Icons.lock_person_outlined,
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _t("Don't have an account? ", 'ليس لديك حساب؟ '),
            style: TextStyle(color: palette.textSecondary),
          ),
          TextButton(
            onPressed: () => context.go('/signup'),
            child: Text(
              _t('Sign Up', 'إنشاء حساب'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: SlideTransition(
          position: _slideAnimation,
          child: Column(
            children: [
              AuthTextField(
                controller: _emailController,
                label: _t('Email Address', 'البريد الإلكتروني'),
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 20),
              AuthTextField(
                controller: _passwordController,
                label: _t('Password', 'كلمة المرور'),
                icon: Icons.lock_outline,
                obscure: _obscurePassword,
                onToggleObscure: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: _requestPasswordReset,
                  child: Text(_t('Forgot Password?', 'نسيت كلمة المرور؟')),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _loading ? null : _signin,
                  child: _loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Text(_t('Sign In', 'تسجيل الدخول')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
