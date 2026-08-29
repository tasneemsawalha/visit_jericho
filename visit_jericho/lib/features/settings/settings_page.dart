import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_palette.dart';
import '../../shared/theme_mode_provider.dart';
import '../auth/auth_locale.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  String _t(
    bool isArabic,
    String en,
    String ar,
  ) {
    return isArabic ? ar : en;
  }

  Future<void> _changeLanguage(
    WidgetRef ref,
    AuthLanguage language,
  ) async {
    ref.read(authLanguageProvider.notifier).state =
        language;

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      'app_language',
      language.name,
    );
  }

  Future<void> _changeTheme(
  WidgetRef ref,
  AppThemeMode mode,
) async {
  await ref
      .read(themeModeProvider.notifier)
      .setMode(mode);
}

  @override
  Widget build(
    BuildContext context,
    WidgetRef ref,
  ) {
    final language = ref.watch(authLanguageProvider);
    final themeMode = ref.watch(themeModeProvider);

    final isArabic = language == AuthLanguage.ar;
    final isDark = themeMode == AppThemeMode.dark;

    final palette = context.palette;

    return Directionality(
      textDirection:
          isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(
          title: Text(
            _t(
              isArabic,
              'Settings',
              'الإعدادات',
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _sectionTitle(
              context,
              _t(
                isArabic,
                'Language',
                'اللغة',
              ),
            ),
            const SizedBox(height: 8),

            _settingsCard(
              context: context,
              child: Column(
                children: [
                  RadioListTile<AuthLanguage>(
                    value: AuthLanguage.en,
                    groupValue: language,
                    activeColor: palette.primary,
                    secondary: Icon(
                      Icons.language_rounded,
                      color: palette.primary,
                    ),
                    title: Text(
                      'English',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Use the app in English',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    onChanged: (value) {
                      if (value == null) return;

                      _changeLanguage(
                        ref,
                        value,
                      );
                    },
                  ),
                  Divider(
                    height: 1,
                    color: palette.borderLight,
                  ),
                  RadioListTile<AuthLanguage>(
                    value: AuthLanguage.ar,
                    groupValue: language,
                    activeColor: palette.primary,
                    secondary: Icon(
                      Icons.translate_rounded,
                      color: palette.primary,
                    ),
                    title: Text(
                      'العربية',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'استخدام التطبيق باللغة العربية',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    onChanged: (value) {
                      if (value == null) return;

                      _changeLanguage(
                        ref,
                        value,
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            _sectionTitle(
              context,
              _t(
                isArabic,
                'Appearance',
                'المظهر',
              ),
            ),
            const SizedBox(height: 8),

            _settingsCard(
              context: context,
              child: SwitchListTile(
                value: isDark,
                activeColor: palette.primary,
                secondary: Icon(
                  isDark
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded,
                  color: palette.primary,
                ),
                title: Text(
                  _t(
                    isArabic,
                    'Dark mode',
                    'الوضع الداكن',
                  ),
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  isDark
                      ? _t(
                          isArabic,
                          'Dark appearance is enabled',
                          'المظهر الداكن مفعّل',
                        )
                      : _t(
                          isArabic,
                          'Light appearance is enabled',
                          'المظهر الفاتح مفعّل',
                        ),
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                  ),
                ),
                onChanged: (value) {
                  _changeTheme(
                    ref,
                    value
                        ? AppThemeMode.dark
                        : AppThemeMode.light,
                  );
                },
              ),
            ),

           const SizedBox(height: 22),

_sectionTitle(
  context,
  _t(
    isArabic,
    'Account',
    'الحساب',
  ),
),
const SizedBox(height: 8),

_settingsCard(
  context: context,
  child: Column(
    children: [
      ListTile(
        leading: Icon(
          Icons.person_outline_rounded,
          color: palette.primary,
        ),
        title: Text(
          _t(
            isArabic,
            'Edit profile',
            'تعديل الملف الشخصي',
          ),
          style: TextStyle(
            color: palette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          _t(
            isArabic,
            'Update your personal information',
            'تحديث معلوماتك الشخصية',
          ),
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 12,
          ),
        ),
        trailing: Icon(
          isArabic
              ? Icons.chevron_left_rounded
              : Icons.chevron_right_rounded,
          color: palette.textMuted,
        ),
        onTap: () {
          context.push('/profile/edit');
        },
      ),

      Divider(
        height: 1,
        color: palette.borderLight,
      ),

      ListTile(
        leading: Icon(
          Icons.lock_outline_rounded,
          color: palette.primary,
        ),
        title: Text(
          _t(
            isArabic,
            'Change password',
            'تغيير كلمة المرور',
          ),
          style: TextStyle(
            color: palette.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          _t(
            isArabic,
            'Create a new account password',
            'إنشاء كلمة مرور جديدة للحساب',
          ),
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 12,
          ),
        ),
        trailing: Icon(
          isArabic
              ? Icons.chevron_left_rounded
              : Icons.chevron_right_rounded,
          color: palette.textMuted,
        ),
        onTap: () {
          context.push('/profile/password');
        },
      ),
    ],
  ),
),

            _sectionTitle(
              context,
              _t(
                isArabic,
                'About these settings',
                'حول هذه الإعدادات',
              ),
            ),
            const SizedBox(height: 8),

            _settingsCard(
              context: context,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: palette.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _t(
                          isArabic,
                          'Your language and appearance preferences are saved on this device.',
                          'يتم حفظ تفضيلات اللغة والمظهر على هذا الجهاز.',
                        ),
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(
    BuildContext context,
    String title,
  ) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: 4,
      ),
      child: Text(
        title,
        style: TextStyle(
          color: palette.textMuted,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
        ),
      ),
    );
  }

  Widget _settingsCard({
    required BuildContext context,
    required Widget child,
  }) {
    final palette = context.palette;

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: palette.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: child,
      ),
    );
  }
}