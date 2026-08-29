import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/auth_service.dart';
import '../auth/auth_locale.dart';
import '../../shared/navigation_helpers.dart';
import '../../core/app_colors.dart';
import '../../core/app_palette.dart';
import '../../shared/app_scaffold.dart';
import '../../shared/app_top_controls.dart';
import '../../shared/image_pick_helper.dart';
import '../../shared/local_image_preview.dart';
import '../../shared/picked_image.dart';

class EditProfilePage extends ConsumerStatefulWidget {
  const EditProfilePage({super.key});

  @override
  ConsumerState<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends ConsumerState<EditProfilePage> {
  final _auth = AuthService();
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _countryController = TextEditingController();
  final _cityController = TextEditingController();
  final _dateOfBirthController = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _avatarUploading = false;
  bool _didChangeProfile = false;
  PickedImage? _localAvatarPreview;
  Map<String, dynamic>? _profile;

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  String _t(String en, String ar) => _isArabic ? ar : en;

  String get _avatarUrl =>
      _localAvatarPreview != null
          ? ''
          : (_profile?['avatar_url'] ?? '').toString().trim();

  String _sanitizePhone(String value) =>
      value.replaceAll(RegExp(r'[^0-9]'), '');

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _countryController.dispose();
    _cityController.dispose();
    _dateOfBirthController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      context.go('/signin');
      return;
    }

    final response = await _auth.getProfile(token);
    if (!mounted) return;

    if (response.statusCode != 200 || response.data is! Map) {
      setState(() => _loading = false);
      return;
    }

    final data = Map<String, dynamic>.from(response.data as Map);
    final profile = data['profile'] is Map
        ? Map<String, dynamic>.from(data['profile'] as Map)
        : <String, dynamic>{};

    _profile = profile;
    _fullNameController.text =
        (profile['full_name'] ?? data['user']?['email'] ?? '').toString();
    _phoneController.text = _sanitizePhone((profile['phone'] ?? '').toString());
    _countryController.text = (profile['country'] ?? '').toString();
    _cityController.text = (profile['city'] ?? '').toString();
    _dateOfBirthController.text = (profile['date_of_birth'] ?? '').toString();

    setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      context.go('/signin');
      return;
    }

    setState(() => _saving = true);
    final response = await _auth.updateProfile(
      token,
      fullName: _fullNameController.text.trim(),
      phone: _sanitizePhone(_phoneController.text.trim()),
      country: _countryController.text.trim(),
      city: _cityController.text.trim(),
      dateOfBirth: _dateOfBirthController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);

    final statusCode = response.statusCode ?? 0;

    if (statusCode >= 200 && statusCode < 300) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t(
              'Profile updated successfully', 'تم تحديث الملف الشخصي بنجاح')),
          backgroundColor: const Color(0xFF2C5364),
          behavior: SnackBarBehavior.floating,
        ),
      );
      safeBackWithResult(context, true, fallbackRoute: '/profile');
      return;
    }

    final message = response.data is Map && response.data['error'] != null
        ? response.data['error'].toString()
        : _t('Unable to update profile', 'تعذّر تحديث الملف الشخصي');

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _uploadAvatar() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      context.go('/signin');
      return;
    }

    final paths = await ImagePickHelper.pickPickedImages(maxCount: 1);
    if (paths.isEmpty) return;
    final picked = paths.first;

    setState(() {
      _localAvatarPreview = picked;
      _avatarUploading = true;
    });
    final response = await _auth.uploadAvatar(token, picked);
    if (!mounted) return;
    setState(() => _avatarUploading = false);

    final statusCode = response.statusCode ?? 0;
    if (statusCode >= 200 && statusCode < 300) {
      final data = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : <String, dynamic>{};
      final profile = data['profile'] is Map
          ? Map<String, dynamic>.from(data['profile'] as Map)
          : null;
      final avatarUrl = (data['avatarUrl'] ?? profile?['avatar_url'] ?? '')
          .toString()
          .trim();

      setState(() {
        _didChangeProfile = true;
        _localAvatarPreview = null;
        _profile = {
          ...?_profile,
          ...?profile,
          if (avatarUrl.isNotEmpty) 'avatar_url': avatarUrl,
        };
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('Profile photo updated', 'تم تحديث صورة الحساب')),
          backgroundColor: const Color(0xFF2C5364),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final message = response.data is Map && response.data['error'] != null
        ? response.data['error'].toString()
        : _t('Unable to upload photo', 'تعذّر رفع الصورة');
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
    const accent = AppColors.accent;

    return AppScaffold(
      showHeroGradient: true,
      body: SafeArea(
            child: Directionality(
              textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
              child: _loading
                  ? Center(
                      child: CircularProgressIndicator(
                        color: accent,
                        strokeWidth: 2.6,
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                onPressed: () => safeBackWithResult(
                                  context,
                                  _didChangeProfile,
                                  fallbackRoute: '/profile',
                                ),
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
                                        _EditableAvatar(
                                          imageUrl: _avatarUrl,
                                          localPreview: _localAvatarPreview,
                                          accent: accent,
                                          uploading: _avatarUploading,
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                _t('Edit Profile',
                                                    'تعديل الملف الشخصي'),
                                                style: TextStyle(
                                                    color: palette.textPrimary,
                                                    fontSize: 26,
                                                    fontWeight:
                                                        FontWeight.w800),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                _t('Update your details for a smoother experience',
                                                    'حدّث بياناتك لتجربة أكثر سلاسة'),
                                                style: TextStyle(
                                                    color: palette.textPrimary
                                                        .withValues(
                                                            alpha: 0.70),
                                                    fontSize: 13,
                                                    height: 1.35),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 18),
                                    _infoRow(_t('Email', 'البريد الإلكتروني'),
                                        (_profile?['email'] ?? '').toString()),
                                    const SizedBox(height: 10),
                                    _infoRow(
                                        _t('Role', 'الدور'),
                                        (_profile?['role'] ?? 'visitor')
                                            .toString()),
                                    const SizedBox(height: 14),
                                    Align(
                                      alignment: AlignmentDirectional.centerStart,
                                      child: OutlinedButton.icon(
                                        onPressed:
                                            _avatarUploading ? null : _uploadAvatar,
                                        icon: _avatarUploading
                                            ? SizedBox(
                                                width: 16,
                                                height: 16,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: accent,
                                                ),
                                              )
                                            : const Icon(Icons.photo_camera_outlined),
                                        label: Text(
                                          _avatarUrl.isEmpty &&
                                                  _localAvatarPreview == null
                                              ? _t('Add profile photo',
                                                  'إضافة صورة للحساب')
                                              : _t('Change profile photo',
                                                  'تغيير صورة الحساب'),
                                        ),
                                      ),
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
                                        controller: _fullNameController,
                                        label: _t('Full Name', 'الاسم الكامل'),
                                        icon: Icons.badge_outlined,
                                        validator: (value) => value == null ||
                                                value.trim().isEmpty
                                            ? _t('Please enter your name',
                                                'أدخل الاسم من فضلك')
                                            : null,
                                      ),
                                      const SizedBox(height: 14),
                                      _field(
                                        controller: _phoneController,
                                        label: _t('Phone', 'الهاتف'),
                                        icon: Icons.phone_outlined,
                                        keyboardType: TextInputType.phone,
                                        inputFormatters: [
                                          FilteringTextInputFormatter.digitsOnly,
                                        ],
                                        validator: (value) {
                                          final digits =
                                              _sanitizePhone(value ?? '');
                                          if (digits.isEmpty) return null;
                                          if (digits.length < 7) {
                                            return _t(
                                              'Phone number is too short',
                                              'رقم الهاتف قصير جدًا',
                                            );
                                          }
                                          return null;
                                        },
                                      ),
                                      const SizedBox(height: 14),
                                      _field(
                                        controller: _cityController,
                                        label: _t('City', 'المدينة'),
                                        icon: Icons.location_city_outlined,
                                      ),
                                      const SizedBox(height: 14),
                                      _field(
                                        controller: _countryController,
                                        label: _t('Country', 'الدولة'),
                                        icon: Icons.public_outlined,
                                      ),
                                      const SizedBox(height: 14),
                                      _field(
                                        controller: _dateOfBirthController,
                                        label: _t(
                                            'Date of Birth', 'تاريخ الميلاد'),
                                        icon: Icons.cake_outlined,
                                        keyboardType: TextInputType.datetime,
                                        helperText: _t('Use YYYY-MM-DD',
                                            'استخدم الصيغة YYYY-MM-DD'),
                                      ),
                                    ],
                                  ),
                                ),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _saving ? null : _save,
                              icon: _saving
                                  ? SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: palette.textPrimary),
                                    )
                                  : const Icon(Icons.save_rounded),
                              label: Text(_t('Save Changes', 'حفظ التغييرات')),
                              style: ElevatedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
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

  Widget _infoRow(String label, String value) {
    final palette = context.palette;
    return Row(
      children: [
        Text(label,
            style: TextStyle(
                color: palette.textMuted, fontSize: 12)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value.isEmpty ? _t('Not available', 'غير متوفر') : value,
            textAlign: TextAlign.end,
            style: TextStyle(
                color: palette.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    String? helperText,
    String? Function(String?)? validator,
  }) {
    final palette = context.palette;
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: TextStyle(color: palette.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        labelStyle: TextStyle(color: palette.textMuted),
        helperStyle: TextStyle(color: palette.textMuted),
        prefixIcon: Icon(icon, color: palette.textMuted),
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

class _EditableAvatar extends StatelessWidget {
  final String imageUrl;
  final PickedImage? localPreview;
  final Color accent;
  final bool uploading;

  const _EditableAvatar({
    required this.imageUrl,
    this.localPreview,
    required this.accent,
    required this.uploading,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(22),
      ),
      clipBehavior: Clip.antiAlias,
      child: uploading
          ? Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: accent,
                ),
              ),
            )
          : localPreview != null
              ? LocalImagePreview.picked(
                  localPreview!,
                  width: 64,
                  height: 64,
                )
              : imageUrl.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => Icon(
                    Icons.edit_rounded,
                    color: palette.textPrimary,
                    size: 32,
                  ),
                )
              : Icon(
                  Icons.edit_rounded,
                  color: palette.textPrimary,
                  size: 32,
                ),
    );
  }
}
