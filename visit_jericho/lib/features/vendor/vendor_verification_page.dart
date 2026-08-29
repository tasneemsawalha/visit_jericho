

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_colors.dart';
import '../../core/app_palette.dart';
import '../../data/vendor_verification_service.dart';
import '../../shared/app_snackbar.dart';
import '../../shared/picked_image.dart';
import '../auth/auth_locale.dart';

class VendorVerificationPage
    extends ConsumerStatefulWidget {
  const VendorVerificationPage({
    super.key,
  });

  @override
  ConsumerState<VendorVerificationPage>
      createState() =>
          _VendorVerificationPageState();
}

class _VendorVerificationPageState
    extends ConsumerState<
        VendorVerificationPage> {
  final _service =
      VendorVerificationService();

  final _nationalIdController =
      TextEditingController();

  final _licenseNumberController =
      TextEditingController();


  Map<String, dynamic> _shop = {};
  Map<String, dynamic> _verification = {};

  PickedImage? _identityDocument;
  PickedImage? _businessLicense;

  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;
  bool _submitting = false;

  String? _loadError;

  bool get _isArabic =>
      ref.watch(authLanguageProvider) ==
      AuthLanguage.ar;

  String _t(
    String en,
    String ar,
  ) {
    return _isArabic ? ar : en;
  }

  String get _status {
    final value =
        _verification['status']
            ?.toString()
            .trim();

    if (
      value == null ||
      value.isEmpty
    ) {
      return 'not_started';
    }

    return value;
  }

  bool get _editable =>
      _status != 'submitted' &&
      _status != 'approved';

  bool get _isBusy =>
    _saving ||
    _uploading ||
    _submitting;

bool get _canSubmit =>
    _hasNationalId &&
    _hasIdentityDocument &&
    _hasLicenseNumber &&
    _hasBusinessLicense &&
    _hasLocation &&
    _hasStorefrontPhoto;

  bool get _hasNationalId =>
      (_verification[
                  'nationalIdLast4'] ??
              '')
          .toString()
          .trim()
          .isNotEmpty;

  bool get _hasIdentityDocument =>
      _verification[
              'hasIdentityDocument'] ==
          true;

  bool get _hasLicenseNumber =>
      (_verification[
                  'businessLicenseNumber'] ??
              '')
          .toString()
          .trim()
          .isNotEmpty;

  bool get _hasBusinessLicense =>
      _verification[
              'hasBusinessLicense'] ==
          true;


  bool get _hasLocation =>
      _shop['hasLocation'] == true;

  bool get _hasStorefrontPhoto =>
      _shop['hasStorefrontPhoto'] ==
          true;


  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nationalIdController.dispose();
    _licenseNumberController.dispose();

    super.dispose();
  }

  Map<String, dynamic> _map(
    dynamic value,
  ) {
    if (value is Map) {
      return Map<String, dynamic>.from(
        value,
      );
    }

    return {};
  }

  Future<String?> _token() async {
    final prefs =
        await SharedPreferences
            .getInstance();

    return prefs.getString(
      'access_token',
    );
  }

  String _responseError(
    dynamic response, {
    String fallback =
        'Something went wrong',
  }) {
    final data = response?.data;

    if (data is Map) {
      final message =
          data['error'] ??
          data['message'];

      if (message != null) {
        return message.toString();
      }
    }

    return fallback;
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }

    final token = await _token();

    if (
      token == null ||
      token.isEmpty
    ) {
      if (!mounted) return;

      context.go('/signin');
      return;
    }

    try {
      final response =
          await _service
              .getVerification(token);

      if (!mounted) return;

      if (
        response.statusCode == 200 &&
        response.data is Map
      ) {
        final data =
            Map<String, dynamic>.from(
          response.data as Map,
        );

        final shop =
            _map(data['shop']);

        final verification =
            _map(
          data['verification'],
        );

        setState(() {
          _shop = shop;
          _verification =
              verification;

          _licenseNumberController
                  .text =
              (
                verification[
                        'businessLicenseNumber'] ??
                    ''
              ).toString();

          _loading = false;
        });

        return;
      }

      setState(() {
        _loading = false;

        _loadError =
            _responseError(
          response,
          fallback: _t(
            'Could not load vendor verification.',
            'تعذر تحميل بيانات التحقق.',
          ),
        );
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _loadError =
            error.toString();
      });
    }
  }

  Future<PickedImage?> _pickDocument({
  required bool allowPdf,
}) async {
  try {
    final allowedExtensions = allowPdf
        ? const [
            'jpg',
            'jpeg',
            'png',
            'webp',
            'pdf',
          ]
        : const [
            'jpg',
            'jpeg',
            'png',
            'webp',
          ];

    final result =
        await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions:
          allowedExtensions,
      allowMultiple: false,

      /*
       * مهم:
       * نحمل Bytes مباشرة على جميع المنصات.
       * لا نستخدم file.path نهائيًا.
       */
      withData: true,
    );

    if (
      result == null ||
      result.files.isEmpty
    ) {
      return null;
    }

    final file =
        result.files.single;

    final fileName =
        file.name.trim().isEmpty
            ? allowPdf
                ? 'document.pdf'
                : 'image.jpg'
            : file.name.trim();

    final extension =
        (
          file.extension ??
          (
            fileName.contains('.')
                ? fileName
                    .split('.')
                    .last
                : ''
          )
        ).toLowerCase();

    if (
      !allowedExtensions.contains(
        extension,
      )
    ) {
      if (mounted) {
        showAppSnackBar(
          context,
          allowPdf
              ? _t(
                  'Only JPG, PNG, WebP, or PDF files are allowed.',
                  'يُسمح فقط بملفات JPG أو PNG أو WebP أو PDF.',
                )
              : _t(
                  'Only JPG, PNG, or WebP images are allowed.',
                  'يُسمح فقط بصور JPG أو PNG أو WebP.',
                ),
          error: true,
        );
      }

      return null;
    }

    if (file.size <= 0) {
      if (mounted) {
        showAppSnackBar(
          context,
          _t(
            'The selected file is empty.',
            'الملف المحدد فارغ.',
          ),
          error: true,
        );
      }

      return null;
    }

    const maxFileSize =
        5 * 1024 * 1024;

    if (
      file.size >
      maxFileSize
    ) {
      if (mounted) {
        showAppSnackBar(
          context,
          _t(
            'The file must be 5 MB or smaller.',
            'يجب ألا يزيد حجم الملف عن 5 ميجابايت.',
          ),
          error: true,
        );
      }

      return null;
    }

    final bytes = file.bytes;

    if (
      bytes == null ||
      bytes.isEmpty
    ) {
      if (mounted) {
        showAppSnackBar(
          context,
          _t(
            'Could not read the selected file.',
            'تعذر قراءة الملف المحدد.',
          ),
          error: true,
        );
      }

      return null;
    }

    return PickedImage(
      /*
       * path يبقى null على كل المنصات.
       * الرفع والمعاينة يعتمدان على bytes.
       */
      path: null,
      bytes: bytes,
      name: fileName,
    );
  } catch (error) {
    if (mounted) {
      showAppSnackBar(
        context,
        _t(
          'Could not select the file: $error',
          'تعذر اختيار الملف: $error',
        ),
        error: true,
      );
    }

    return null;
  }
}

  Future<void>
      _selectIdentityDocument() async {
    if (!_editable || _isBusy) {
      return;
    }

    final document =
        await _pickDocument(
      allowPdf: false,
    );

    if (
      document == null ||
      !mounted
    ) {
      return;
    }

    setState(() {
      _identityDocument =
          document;
    });
  }

  Future<void>
      _selectBusinessLicense() async {
    if (!_editable || _isBusy) {
      return;
    }

    final document =
        await _pickDocument(
      allowPdf: true,
    );

    if (
      document == null ||
      !mounted
    ) {
      return;
    }

    setState(() {
      _businessLicense =
          document;
    });
  }

  Future<void> _saveDetails() async {
    if (!_editable || _isBusy) {
      return;
    }

    final nationalId =
        _nationalIdController.text
            .trim();

    final licenseNumber =
        _licenseNumberController.text
            .trim();

    if (
      nationalId.isEmpty &&
      licenseNumber.isEmpty
    ) {
      showAppSnackBar(
        context,
        _t(
          'Enter the national ID or business license number.',
          'أدخلي رقم الهوية أو رقم رخصة المتجر.',
        ),
        error: true,
      );

      return;
    }

    final token = await _token();

    if (
      token == null ||
      token.isEmpty
    ) {
      if (mounted) {
        context.go('/signin');
      }

      return;
    }

    setState(() {
      _saving = true;
    });

    try {
      final response =
          await _service.saveDraft(
        token,
        nationalId:
            nationalId.isEmpty
                ? null
                : nationalId,
        businessLicenseNumber:
            licenseNumber.isEmpty
                ? null
                : licenseNumber,
      );

      if (!mounted) return;

      if (
        response.statusCode == 200
      ) {
        _nationalIdController
            .clear();

        showAppSnackBar(
          context,
          _t(
            'Verification details saved.',
            'تم حفظ بيانات التحقق.',
          ),
        );

        await _load();
        return;
      }

      showAppSnackBar(
        context,
        _responseError(
          response,
          fallback: _t(
            'Could not save verification details.',
            'تعذر حفظ بيانات التحقق.',
          ),
        ),
        error: true,
      );
    } catch (error) {
      if (mounted) {
        showAppSnackBar(
          context,
          error.toString(),
          error: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void>
      _uploadDocuments() async {
    if (!_editable || _isBusy) {
      return;
    }

    if (
      _identityDocument == null &&
      _businessLicense == null
    ) {
      showAppSnackBar(
        context,
        _t(
          'Select at least one document.',
          'اختاري وثيقة واحدة على الأقل.',
        ),
        error: true,
      );

      return;
    }

    final token = await _token();

    if (
      token == null ||
      token.isEmpty
    ) {
      if (mounted) {
        context.go('/signin');
      }

      return;
    }

    setState(() {
      _uploading = true;
    });

    try {
      final response =
          await _service
              .uploadDocuments(
        token,
        identityDocument:
            _identityDocument,
        businessLicense:
            _businessLicense,
      );

      if (!mounted) return;

      if (
        response.statusCode == 200
      ) {
        setState(() {
          _identityDocument =
              null;

          _businessLicense =
              null;
        });

        showAppSnackBar(
          context,
          _t(
            'Documents uploaded successfully.',
            'تم رفع الوثائق بنجاح.',
          ),
        );

        await _load();
        return;
      }

      showAppSnackBar(
        context,
        _responseError(
          response,
          fallback: _t(
            'Could not upload documents.',
            'تعذر رفع الوثائق.',
          ),
        ),
        error: true,
      );
    } catch (error) {
      if (mounted) {
        showAppSnackBar(
          context,
          error.toString(),
          error: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
        });
      }
    }
  }


  Future<void>
      _submitVerification() async {
    if (!_editable || _isBusy) {
      return;
    }

    final token = await _token();

    if (
      token == null ||
      token.isEmpty
    ) {
      if (mounted) {
        context.go('/signin');
      }

      return;
    }

    setState(() {
      _submitting = true;
    });

    try {
      final response =
          await _service
              .submitVerification(
        token,
      );

      if (!mounted) return;

      if (
        response.statusCode == 200
      ) {
        showAppSnackBar(
          context,
          _t(
            'Your verification application was sent to the admin.',
            'تم إرسال طلب التحقق إلى الإدارة.',
          ),
        );

        await _load();
        return;
      }

      showAppSnackBar(
        context,
        _responseError(
          response,
          fallback: _t(
            'Could not submit verification.',
            'تعذر إرسال طلب التحقق.',
          ),
        ),
        error: true,
      );
    } catch (error) {
      if (mounted) {
        showAppSnackBar(
          context,
          error.toString(),
          error: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  Color _statusColor(
    String status,
  ) {
    switch (status) {
      case 'approved':
        return AppColors.success;

      case 'rejected':
        return AppColors.error;

      case 'needs_changes':
        return AppColors.warning;

      case 'submitted':
        return AppColors.info;

      case 'draft':
        return const Color(
          0xFF7C3AED,
        );

      default:
        return AppColors.textMuted;
    }
  }

  String _statusLabel(
    String status,
  ) {
    switch (status) {
      case 'draft':
        return _t(
          'Draft',
          'مسودة',
        );

      case 'submitted':
        return _t(
          'Under review',
          'قيد المراجعة',
        );

      case 'needs_changes':
        return _t(
          'Changes required',
          'مطلوب تعديلات',
        );

      case 'approved':
        return _t(
          'Verified',
          'تم التحقق',
        );

      case 'rejected':
        return _t(
          'Rejected',
          'مرفوض',
        );

      default:
        return _t(
          'Not started',
          'لم يبدأ',
        );
    }
  }

  String _statusDescription(
    String status,
  ) {
    switch (status) {
      case 'submitted':
        return _t(
          'Your documents are currently being reviewed by the admin.',
          'وثائقك قيد المراجعة حاليًا من الإدارة.',
        );

      case 'needs_changes':
        return _t(
          'Review the admin notes, update the requested information, then submit again.',
          'راجعي ملاحظات الإدارة وعدّلي المعلومات المطلوبة ثم أرسلي الطلب مجددًا.',
        );

      case 'approved':
        return _t(
          'Your identity and business documents have been approved.',
          'تم اعتماد هويتك ووثائق المتجر.',
        );

      case 'rejected':
        return _t(
          'The application was rejected. You can correct the information and submit it again.',
          'تم رفض الطلب. يمكنك تصحيح المعلومات وإرساله مرة أخرى.',
        );

      case 'draft':
        return _t(
          'Complete all required information before submitting the application.',
          'أكملي جميع المعلومات المطلوبة قبل إرسال الطلب.',
        );

      default:
        return _t(
          'Start by entering your information and uploading the required documents.',
          'ابدئي بإدخال معلوماتك ورفع الوثائق المطلوبة.',
        );
    }
  }

  String _formatBytes(
    int length,
  ) {
    final kb = length / 1024;

    if (kb < 1024) {
      return '${kb.toStringAsFixed(1)} KB';
    }

    final mb = kb / 1024;

    return '${mb.toStringAsFixed(1)} MB';
  }

  bool _isPdf(
    String name,
  ) {
    return name
        .toLowerCase()
        .endsWith('.pdf');
  }

  Widget _sectionCard({
    required Widget child,
  }) {
    final palette =
        context.palette;

    return Container(
      width: double.infinity,
      padding:
          const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius:
            BorderRadius.circular(20),
        border: Border.all(
          color: palette.borderLight,
        ),
        boxShadow: [
          BoxShadow(
            color: palette.shadowColor,
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _requirementRow({
    required IconData icon,
    required String title,
    required bool complete,
    String? subtitle,
  }) {
    final palette =
        context.palette;

    final color = complete
        ? AppColors.success
        : AppColors.warning;

    return Padding(
      padding:
          const EdgeInsets.symmetric(
        vertical: 6,
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(
                alpha: 0.12,
              ),
              borderRadius:
                  BorderRadius.circular(
                11,
              ),
            ),
            child: Icon(
              complete
                  ? Icons
                      .check_rounded
                  : icon,
              size: 19,
              color: color,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment
                      .start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color:
                        palette.textPrimary,
                    fontWeight:
                        FontWeight.w700,
                    fontSize: 14,
                  ),
                ),

                if (
                  subtitle != null &&
                  subtitle.isNotEmpty
                ) ...[
                  const SizedBox(
                    height: 3,
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: palette
                          .textSecondary,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(width: 8),

          Text(
            complete
                ? _t(
                    'Done',
                    'مكتمل',
                  )
                : _t(
                    'Required',
                    'مطلوب',
                  ),
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight:
                  FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _documentCard({
    required String title,
    required String description,
    required IconData icon,
    required bool uploaded,
    required PickedImage? selected,
    required bool allowPdf,
    required VoidCallback onSelect,
    required VoidCallback onRemove,
  }) {
    final palette =
        context.palette;

    final hasSelected =
        selected != null;

    return Container(
      width: double.infinity,
      padding:
          const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius:
            BorderRadius.circular(16),
        border: Border.all(
          color: hasSelected
              ? palette.primary
              : palette.border,
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: palette.primary
                      .withValues(
                    alpha: 0.12,
                  ),
                  borderRadius:
                      BorderRadius
                          .circular(13),
                ),
                child: Icon(
                  icon,
                  color: palette.primary,
                  size: 23,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment
                          .start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: palette
                            .textPrimary,
                        fontWeight:
                            FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),

                    const SizedBox(
                      height: 3,
                    ),

                    Text(
                      description,
                      style: TextStyle(
                        color: palette
                            .textSecondary,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),

              if (uploaded)
                const Icon(
                  Icons
                      .verified_rounded,
                  color:
                      AppColors.success,
                ),
            ],
          ),

          if (selected != null) ...[
            const SizedBox(height: 14),

            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.all(
                10,
              ),
              decoration:
                  BoxDecoration(
                color: palette.surface,
                borderRadius:
                    BorderRadius.circular(
                  13,
                ),
                border: Border.all(
                  color:
                      palette.borderLight,
                ),
              ),
              child: Row(
                children: [
                  if (
                    !_isPdf(
                      selected.name,
                    )
                  )
                    ClipRRect(
                      borderRadius:
                          BorderRadius
                              .circular(10),
                      child: Image.memory(
                        selected.bytes,
                        width: 58,
                        height: 58,
                        fit: BoxFit.cover,
                        errorBuilder:
                            (
                          context,
                          error,
                          stackTrace,
                        ) {
                          return Container(
                            width: 58,
                            height: 58,
                            alignment:
                                Alignment
                                    .center,
                            child: const Icon(
                              Icons
                                  .image_not_supported_outlined,
                            ),
                          );
                        },
                      ),
                    )
                  else
                    Container(
                      width: 58,
                      height: 58,
                      decoration:
                          BoxDecoration(
                        color: AppColors
                            .error
                            .withValues(
                          alpha: 0.1,
                        ),
                        borderRadius:
                            BorderRadius
                                .circular(
                          10,
                        ),
                      ),
                      child: const Icon(
                        Icons
                            .picture_as_pdf_rounded,
                        color:
                            AppColors.error,
                      ),
                    ),

                  const SizedBox(
                    width: 12,
                  ),

                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment
                              .start,
                      children: [
                        Text(
                          selected.name,
                          maxLines: 2,
                          overflow:
                              TextOverflow
                                  .ellipsis,
                          style: TextStyle(
                            color: palette
                                .textPrimary,
                            fontWeight:
                                FontWeight
                                    .w700,
                            fontSize: 13,
                          ),
                        ),

                        const SizedBox(
                          height: 4,
                        ),

                        Text(
                          _formatBytes(
                            selected
                                .bytes
                                .length,
                          ),
                          style: TextStyle(
                            color: palette
                                .textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),

                  IconButton(
                    tooltip: _t(
                      'Remove',
                      'إزالة',
                    ),
                    onPressed:
                        _isBusy
                            ? null
                            : onRemove,
                    icon: const Icon(
                      Icons
                          .close_rounded,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child:
                    OutlinedButton.icon(
                  onPressed:
                      !_editable ||
                              _isBusy
                          ? null
                          : onSelect,
                  icon: const Icon(
                    Icons
                        .upload_file_rounded,
                  ),
                  label: Text(
                    selected == null
                        ? _t(
                            'Select file',
                            'اختيار ملف',
                          )
                        : _t(
                            'Replace file',
                            'استبدال الملف',
                          ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 7),

          Text(
            allowPdf
                ? _t(
                    'Allowed: JPG, PNG, WebP or PDF — maximum 5 MB.',
                    'المسموح: JPG أو PNG أو WebP أو PDF — بحد أقصى 5 ميجابايت.',
                  )
                : _t(
                    'Allowed: JPG, PNG or WebP — maximum 5 MB.',
                    'المسموح: JPG أو PNG أو WebP — بحد أقصى 5 ميجابايت.',
                  ),
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    final palette =
        context.palette;

    final statusColor =
        _statusColor(_status);

    final adminNotes =
        (_verification[
                    'adminNotes'] ??
                '')
            .toString()
            .trim();

    return Scaffold(
      backgroundColor:
          palette.background,

      appBar: AppBar(
        backgroundColor:
            palette.background,
        surfaceTintColor:
            Colors.transparent,
        elevation: 0,

        leading: IconButton(
          tooltip: _t(
            'Back',
            'رجوع',
          ),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/vendor');
            }
          },
          icon: Icon(
            _isArabic
                ? Icons
                    .arrow_forward_rounded
                : Icons
                    .arrow_back_rounded,
          ),
        ),

        title: Text(
          _t(
            'Vendor Verification',
            'التحقق من بيانات البائع',
          ),
          style: TextStyle(
            color: palette.textPrimary,
            fontWeight:
                FontWeight.w800,
          ),
        ),
      ),

      body: RefreshIndicator(
        onRefresh: _load,
        color: palette.primary,

        child: _loading
            ? ListView(
                physics:
                    const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 180),
                  Center(
                    child:
                        CircularProgressIndicator(),
                  ),
                ],
              )
            : _loadError != null
                ? ListView(
                    padding:
                        const EdgeInsets
                            .all(20),
                    physics:
                        const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(
                        height: 80,
                      ),

                      Icon(
                        Icons
                            .error_outline_rounded,
                        size: 54,
                        color:
                            AppColors.error,
                      ),

                      const SizedBox(
                        height: 16,
                      ),

                      Text(
                        _loadError!,
                        textAlign:
                            TextAlign.center,
                        style: TextStyle(
                          color: palette
                              .textSecondary,
                          fontSize: 15,
                        ),
                      ),

                      const SizedBox(
                        height: 16,
                      ),

                      FilledButton(
                        onPressed: _load,
                        child: Text(
                          _t(
                            'Try again',
                            'إعادة المحاولة',
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView(
                    padding:
                        const EdgeInsets
                            .fromLTRB(
                      18,
                      8,
                      18,
                      34,
                    ),
                    children: [
                      Container(
                        width:
                            double.infinity,
                        padding:
                            const EdgeInsets
                                .all(18),
                        decoration:
                            BoxDecoration(
                          color: statusColor
                              .withValues(
                            alpha: 0.11,
                          ),
                          borderRadius:
                              BorderRadius
                                  .circular(
                            20,
                          ),
                          border:
                              Border.all(
                            color:
                                statusColor
                                    .withValues(
                              alpha: 0.35,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment
                                  .start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration:
                                      BoxDecoration(
                                    color:
                                        statusColor
                                            .withValues(
                                      alpha:
                                          0.16,
                                    ),
                                    borderRadius:
                                        BorderRadius
                                            .circular(
                                      15,
                                    ),
                                  ),
                                  child: Icon(
                                    _status ==
                                            'approved'
                                        ? Icons
                                            .verified_user_rounded
                                        : Icons
                                            .badge_outlined,
                                    color:
                                        statusColor,
                                  ),
                                ),

                                const SizedBox(
                                  width: 13,
                                ),

                                Expanded(
                                  child:
                                      Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment
                                            .start,
                                    children: [
                                      Text(
                                        _t(
                                          'Verification status',
                                          'حالة التحقق',
                                        ),
                                        style:
                                            TextStyle(
                                          color:
                                              palette.textSecondary,
                                          fontSize:
                                              12,
                                        ),
                                      ),

                                      const SizedBox(
                                        height:
                                            3,
                                      ),

                                      Text(
                                        _statusLabel(
                                          _status,
                                        ),
                                        style:
                                            TextStyle(
                                          color:
                                              statusColor,
                                          fontSize:
                                              17,
                                          fontWeight:
                                              FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(
                              height: 13,
                            ),

                            Text(
                              _statusDescription(
                                _status,
                              ),
                              style:
                                  TextStyle(
                                color: palette
                                    .textSecondary,
                                fontSize: 13,
                                height: 1.45,
                              ),
                            ),

                            if (
                              adminNotes
                                  .isNotEmpty
                            ) ...[
                              const SizedBox(
                                height: 13,
                              ),

                              Container(
                                width: double
                                    .infinity,
                                padding:
                                    const EdgeInsets
                                        .all(
                                  12,
                                ),
                                decoration:
                                    BoxDecoration(
                                  color: palette
                                      .surface,
                                  borderRadius:
                                      BorderRadius
                                          .circular(
                                    13,
                                  ),
                                ),
                                child: Text(
                                  '${_t('Admin notes', 'ملاحظات الإدارة')}: $adminNotes',
                                  style:
                                      TextStyle(
                                    color: palette
                                        .textPrimary,
                                    fontSize:
                                        13,
                                    height:
                                        1.4,
                                    fontWeight:
                                        FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(
                        height: 16,
                      ),

                      _sectionCard(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment
                                  .start,
                          children: [
                            Text(
                              _t(
                                'Application requirements',
                                'متطلبات طلب التحقق',
                              ),
                              style:
                                  TextStyle(
                                color: palette
                                    .textPrimary,
                                fontSize: 17,
                                fontWeight:
                                    FontWeight.w900,
                              ),
                            ),

                            const SizedBox(
                              height: 10,
                            ),

                            _requirementRow(
                              icon: Icons
                                  .badge_outlined,
                              title: _t(
                                'National ID number',
                                'رقم الهوية',
                              ),
                              complete:
                                  _hasNationalId,
                              subtitle:
                                  _hasNationalId
                                      ? _t(
                                          'Saved ID ending in ${_verification['nationalIdLast4']}.',
                                          'تم حفظ هوية تنتهي بالأرقام ${_verification['nationalIdLast4']}.',
                                        )
                                      : null,
                            ),

                            _requirementRow(
                              icon: Icons
                                  .image_outlined,
                              title: _t(
                                'Identity document',
                                'صورة الهوية',
                              ),
                              complete:
                                  _hasIdentityDocument,
                            ),

                            _requirementRow(
                              icon: Icons
                                  .numbers_rounded,
                              title: _t(
                                'Business license number',
                                'رقم رخصة المتجر',
                              ),
                              complete:
                                  _hasLicenseNumber,
                            ),

                            _requirementRow(
                              icon: Icons
                                  .description_outlined,
                              title: _t(
                                'Business license document',
                                'وثيقة رخصة المتجر',
                              ),
                              complete:
                                  _hasBusinessLicense,
                            ),

                           

                            _requirementRow(
                              icon: Icons
                                  .location_on_outlined,
                              title: _t(
                                'Shop location',
                                'موقع المتجر',
                              ),
                              complete:
                                  _hasLocation,
                            ),

                            _requirementRow(
                              icon: Icons
                                  .storefront_outlined,
                              title: _t(
                                'Storefront photo',
                                'صورة واجهة المتجر',
                              ),
                              complete:
                                  _hasStorefrontPhoto,
                            ),

                            if (
  !_hasLocation ||
  !_hasStorefrontPhoto
) ...[
                              const SizedBox(
                                height: 10,
                              ),

                              OutlinedButton.icon(
                                onPressed:
                                    _isBusy
                                        ? null
                                        : () {
                                            context.go(
                                              '/vendor?tab=1',
                                            );
                                          },
                                icon: const Icon(
                                  Icons
                                      .storefront_rounded,
                                ),
                                label: Text(
                                  _t(
                                    'Complete My Shop information',
                                    'إكمال معلومات المتجر',
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(
                        height: 16,
                      ),

                      _sectionCard(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment
                                  .start,
                          children: [
                            Text(
                              _t(
                                'Identity information',
                                'معلومات الهوية',
                              ),
                              style:
                                  TextStyle(
                                color: palette
                                    .textPrimary,
                                fontSize: 17,
                                fontWeight:
                                    FontWeight.w900,
                              ),
                            ),

                            const SizedBox(
                              height: 7,
                            ),

                            Text(
                              _t(
                                'Your full ID number is converted to a protected hash and is not returned to the application.',
                                'يتم تحويل رقم الهوية الكامل إلى بصمة مشفرة ولا تتم إعادته إلى التطبيق.',
                              ),
                              style:
                                  TextStyle(
                                color: palette
                                    .textSecondary,
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),

                            const SizedBox(
                              height: 14,
                            ),

                            TextField(
                              controller:
                                  _nationalIdController,
                              enabled:
                                  _editable &&
                                  !_isBusy,
                              keyboardType:
                                  TextInputType
                                      .number,
                              obscureText:
                                  true,
                              enableSuggestions:
                                  false,
                              autocorrect:
                                  false,
                              decoration:
                                  InputDecoration(
                                labelText: _t(
                                  'National ID number',
                                  'رقم الهوية',
                                ),
                                hintText:
                                    _hasNationalId
                                        ? _t(
                                            'Saved — enter only to replace',
                                            'محفوظ — أدخليه فقط للاستبدال',
                                          )
                                        : null,
                                prefixIcon:
                                    const Icon(
                                  Icons
                                      .badge_outlined,
                                ),
                              ),
                            ),

                            const SizedBox(
                              height: 14,
                            ),

                            _documentCard(
                              title: _t(
                                'Identity document',
                                'صورة الهوية',
                              ),
                              description: _t(
                                'Upload a clear photo of the identity document.',
                                'ارفعي صورة واضحة لوثيقة الهوية.',
                              ),
                              icon: Icons
                                  .contact_page_outlined,
                              uploaded:
                                  _hasIdentityDocument,
                              selected:
                                  _identityDocument,
                              allowPdf: false,
                              onSelect:
                                  _selectIdentityDocument,
                              onRemove: () {
                                setState(() {
                                  _identityDocument =
                                      null;
                                });
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(
                        height: 16,
                      ),

                      _sectionCard(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment
                                  .start,
                          children: [
                            Text(
                              _t(
                                'Business license',
                                'رخصة المتجر',
                              ),
                              style:
                                  TextStyle(
                                color: palette
                                    .textPrimary,
                                fontSize: 17,
                                fontWeight:
                                    FontWeight.w900,
                              ),
                            ),

                            const SizedBox(
                              height: 14,
                            ),

                            TextField(
                              controller:
                                  _licenseNumberController,
                              enabled:
                                  _editable &&
                                  !_isBusy,
                              decoration:
                                  InputDecoration(
                                labelText: _t(
                                  'Business license number',
                                  'رقم رخصة المتجر',
                                ),
                                prefixIcon:
                                    const Icon(
                                  Icons
                                      .numbers_rounded,
                                ),
                              ),
                            ),

                            const SizedBox(
                              height: 14,
                            ),

                            _documentCard(
                              title: _t(
                                'Business license document',
                                'وثيقة رخصة المتجر',
                              ),
                              description: _t(
                                'Upload a clear image or PDF of the valid business license.',
                                'ارفعي صورة واضحة أو ملف PDF لرخصة المتجر السارية.',
                              ),
                              icon: Icons
                                  .description_outlined,
                              uploaded:
                                  _hasBusinessLicense,
                              selected:
                                  _businessLicense,
                              allowPdf: true,
                              onSelect:
                                  _selectBusinessLicense,
                              onRemove: () {
                                setState(() {
                                  _businessLicense =
                                      null;
                                });
                              },
                            ),

                            const SizedBox(
                              height: 14,
                            ),

                            FilledButton.icon(
                              onPressed:
                                  !_editable ||
                                          _isBusy
                                      ? null
                                      : _saveDetails,
                              icon: _saving
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child:
                                          CircularProgressIndicator(
                                        strokeWidth:
                                            2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons
                                          .save_outlined,
                                    ),
                              label: Text(
                                _saving
                                    ? _t(
                                        'Saving...',
                                        'جارٍ الحفظ...',
                                      )
                                    : _t(
                                        'Save ID and license number',
                                        'حفظ رقم الهوية والرخصة',
                                      ),
                              ),
                            ),

                            if (
                              _identityDocument !=
                                      null ||
                              _businessLicense !=
                                  null
                            ) ...[
                              const SizedBox(
                                height: 10,
                              ),

                              OutlinedButton.icon(
                                onPressed:
                                    !_editable ||
                                            _isBusy
                                        ? null
                                        : _uploadDocuments,
                                icon: _uploading
                                    ? const SizedBox(
                                        width:
                                            18,
                                        height:
                                            18,
                                        child:
                                            CircularProgressIndicator(
                                          strokeWidth:
                                              2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons
                                            .cloud_upload_outlined,
                                      ),
                                label: Text(
                                  _uploading
                                      ? _t(
                                          'Uploading...',
                                          'جارٍ الرفع...',
                                        )
                                      : _t(
                                          'Upload selected documents',
                                          'رفع الوثائق المحددة',
                                        ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),


                      const SizedBox(
                        height: 18,
                      ),

                      FilledButton.icon(
                        style: FilledButton.styleFrom(
  minimumSize: const Size(
    double.infinity,
    56,
  ),
  backgroundColor:
      AppColors.success,
  foregroundColor:
      Colors.white,
  disabledBackgroundColor:
      palette.border,
  disabledForegroundColor:
      palette.textMuted,
),
                       onPressed:
    !_editable ||
            _isBusy ||
            !_canSubmit
        ? null
        : _submitVerification,
                        icon: _submitting
                            ? const SizedBox(
                                width: 19,
                                height: 19,
                                child:
                                    CircularProgressIndicator(
                                  strokeWidth:
                                      2,
                                  color:
                                      Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons
                                    .send_rounded,
                              ),
                        label: Text(
                          _submitting
                              ? _t(
                                  'Submitting...',
                                  'جارٍ الإرسال...',
                                )
                              : _t(
                                  'Submit application for review',
                                  'إرسال الطلب للمراجعة',
                                ),
                          style:
                              const TextStyle(
                            fontWeight:
                                FontWeight.w900,
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 10,
                      ),

                    Text(
  _status == 'submitted'
      ? _t(
          'Your application has been submitted and is waiting for admin review.',
          'تم إرسال طلبك وهو الآن بانتظار مراجعة الإدارة.',
        )
      : _status == 'approved'
          ? _t(
              'Your verification application has been approved.',
              'تمت الموافقة على طلب التحقق.',
            )
          : _canSubmit
              ? _t(
                  'Your application is ready to be submitted for admin review.',
                  'طلبك جاهز للإرسال لمراجعة الإدارة.',
                )
              : _t(
                  'Complete all required information before submitting the application.',
                  'أكملي جميع المتطلبات قبل إرسال الطلب للمراجعة.',
                ),
  textAlign: TextAlign.center,
  style: TextStyle(
    color: palette.textMuted,
    fontSize: 11,
    height: 1.4,
  ),
),
                    ],
                  ),
      ),
    );
  }
}
