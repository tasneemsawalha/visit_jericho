import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/auth_service.dart';
import '../auth/auth_locale.dart';
import '../../core/app_colors.dart';
import '../../core/app_palette.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../../shared/navigation_helpers.dart';

class ChangePasswordPage extends ConsumerStatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  ConsumerState<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends ConsumerState<ChangePasswordPage> {
  final _auth = AuthService();
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _saving = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  String _t(String en, String ar) => _isArabic ? ar : en;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      context.go('/signin');
      return;
    }

    setState(() => _saving = true);
    final response =
        await _auth.changePassword(token, _passwordController.text.trim());
    if (!mounted) return;
    setState(() => _saving = false);

    final statusCode = response.statusCode ?? 0;

    if (statusCode >= 200 && statusCode < 300) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t(
              'Password updated successfully', 'تم تحديث كلمة المرور بنجاح')),
          backgroundColor: const Color(0xFF2C5364),
          behavior: SnackBarBehavior.floating,
        ),
      );
      safeBackWithResult(context, true, fallbackRoute: '/profile');
      return;
    }

    final message = response.data is Map && response.data['error'] != null
        ? response.data['error'].toString()
        : _t('Unable to change password', 'تعذّر تغيير كلمة المرور');

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accent = AppColors.accent;

    return AppScaffold(
      showHeroGradient: true,
      body: SafeArea(
            child: Directionality(
              textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () =>
                              safeBack(context, fallbackRoute: '/profile'),
                          icon: Icon(Icons.arrow_back_rounded,
                              color: palette.textPrimary),
                          tooltip: _t('Back', 'رجوع'),
                        ),
                        const Spacer(),
                        const AppTopControls(compact: true),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: AppSurface.card(context,radius: 28),
                      child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 64,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(22),
                                    ),
                                    child: Icon(Icons.lock_reset_rounded,
                                        color: palette.textPrimary, size: 32),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _t('Change Password',
                                              'تغيير كلمة المرور'),
                                          style: TextStyle(
                                              color: palette.textPrimary,
                                              fontSize: 26,
                                              fontWeight: FontWeight.w800),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _t('Create a stronger password for your account',
                                              'أنشئ كلمة مرور أقوى لحسابك'),
                                          style: TextStyle(
                                              color: palette.textPrimary
                                                  .withValues(alpha: 0.70),
                                              fontSize: 13,
                                              height: 1.35),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Text(
                                _t('This update applies immediately to your active account session.',
                                    'هذا التحديث ينعكس فورًا على جلسة الحساب الحالية.'),
                                style: TextStyle(
                                    color: palette.textPrimary.withValues(alpha: 0.72),
                                    height: 1.5),
                              ),
                            ],
                          ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: AppSurface.card(context,radius: 24),
                      child: Form(
                            key: _formKey,
                            child: Column(
                              children: [
                                _field(
                                  controller: _passwordController,
                                  label:
                                      _t('New Password', 'كلمة المرور الجديدة'),
                                  obscureText: _obscurePassword,
                                  onToggleVisibility: () => setState(() =>
                                      _obscurePassword = !_obscurePassword),
                                  helperText: _t('Use at least 8 characters',
                                      'استخدم 8 أحرف على الأقل'),
                                  validator: (value) {
                                    if (value == null || value.length < 8) {
                                      return _t(
                                          'Password must be at least 8 characters',
                                          'كلمة المرور يجب أن تكون 8 أحرف على الأقل');
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                                _field(
                                  controller: _confirmController,
                                  label: _t(
                                      'Confirm Password', 'تأكيد كلمة المرور'),
                                  obscureText: _obscureConfirm,
                                  onToggleVisibility: () => setState(
                                      () => _obscureConfirm = !_obscureConfirm),
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return _t('Please confirm your password',
                                          'يرجى تأكيد كلمة المرور');
                                    }
                                    if (value != _passwordController.text) {
                                      return _t('Passwords do not match',
                                          'كلمتا المرور غير متطابقتين');
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _saving ? null : _submit,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.security_rounded),
                        label: Text(_t('Update Password', 'تحديث كلمة المرور')),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required bool obscureText,
    required VoidCallback onToggleVisibility,
    String? helperText,
    String? Function(String?)? validator,
  }) {
    final palette = context.palette;
    return TextFormField(
      controller: controller,
      validator: validator,
      obscureText: obscureText,
      style: TextStyle(color: palette.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        labelStyle: TextStyle(color: palette.textMuted),
        helperStyle: TextStyle(color: palette.textMuted),
        prefixIcon: Icon(Icons.lock_outline, color: palette.textMuted),
        suffixIcon: IconButton(
          onPressed: onToggleVisibility,
          icon: Icon(obscureText ? Icons.visibility_off : Icons.visibility,
              color: palette.textMuted),
        ),
        filled: true,
        fillColor: palette.surfaceElevated,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.accent, width: 1.5),
        ),
      ),
    );
  }
}
