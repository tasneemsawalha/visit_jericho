import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_palette.dart';
import '../../data/auth_service.dart';
import '../auth/auth_locale.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() =>
      _NotificationsPageState();
}

class _NotificationsPageState
    extends ConsumerState<NotificationsPage> {
  final _auth = AuthService();

  bool _loading = true;

  String _role = '';

  bool _orderNotificationsEnabled = true;
  bool _tourNotificationsEnabled = true;
  bool _guideBookingNotificationsEnabled = true;

  bool _savingOrder = false;
  bool _savingTour = false;
  bool _savingGuideBooking = false;

  bool get _isArabic =>
      ref.watch(authLanguageProvider) ==
      AuthLanguage.ar;

  String _t(String en, String ar) =>
      _isArabic ? ar : en;

  bool get _isGuide =>
      _role.trim().toLowerCase() == 'guide';

  bool get _isCustomer {
    final role = _role.trim().toLowerCase();

    return role == 'visitor' ||
        role == 'student' ||
        role == 'family';
  }

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<String?> _accessToken() async {
    final prefs =
        await SharedPreferences.getInstance();

    return prefs.getString('access_token');
  }

  Future<void> _loadPreferences() async {
    try {
      final token = await _accessToken();

      if (token == null || token.isEmpty) {
        if (mounted) {
          setState(() {
            _loading = false;
          });
        }
        return;
      }

      String role = '';

      final profileResponse =
          await _auth.getProfile(token);

      if (profileResponse.statusCode == 200 &&
          profileResponse.data is Map) {
        final profileData =
            Map<String, dynamic>.from(
          profileResponse.data as Map,
        );

        final rawProfile =
            profileData['profile'];

        if (rawProfile is Map) {
          role =
              (rawProfile['role'] ?? '')
                  .toString();
        } else {
          role =
              (profileData['role'] ?? '')
                  .toString();
        }
      }

      final response =
          await _auth.getNotificationPreferences(
        token,
      );

      if (!mounted) return;

      if (response.statusCode == 200 &&
          response.data is Map) {
        final data =
            Map<String, dynamic>.from(
          response.data as Map,
        );

        setState(() {
          _role = role;

          _orderNotificationsEnabled =
              data['orderNotificationsEnabled'] !=
                  false;

          _tourNotificationsEnabled =
              data['tourNotificationsEnabled'] !=
                  false;

          _guideBookingNotificationsEnabled =
              data[
                      'guideBookingNotificationsEnabled'] !=
                  false;

          _loading = false;
        });
      } else {
        setState(() {
          _role = role;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
        });

        _showError();
      }
    }
  }

  void _showError() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _t(
            'Could not update notification settings',
            'تعذر تحديث إعدادات الإشعارات',
          ),
        ),
      ),
    );
  }

  Future<void> _setOrderNotifications(
    bool enabled,
  ) async {
    if (_savingOrder) return;

    final oldValue =
        _orderNotificationsEnabled;

    setState(() {
      _orderNotificationsEnabled = enabled;
      _savingOrder = true;
    });

    try {
      final token = await _accessToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Missing access token',
        );
      }

      final response =
          await _auth
              .updateNotificationPreferences(
        token,
        orderNotificationsEnabled: enabled,
      );

      if (response.statusCode != 200) {
        throw Exception(
          'Could not update order notifications',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _orderNotificationsEnabled =
              oldValue;
        });

        _showError();
      }
    } finally {
      if (mounted) {
        setState(() {
          _savingOrder = false;
        });
      }
    }
  }

  Future<void> _setTourNotifications(
    bool enabled,
  ) async {
    if (_savingTour) return;

    final oldValue =
        _tourNotificationsEnabled;

    setState(() {
      _tourNotificationsEnabled = enabled;
      _savingTour = true;
    });

    try {
      final token = await _accessToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Missing access token',
        );
      }

      final response =
          await _auth
              .updateNotificationPreferences(
        token,
        tourNotificationsEnabled: enabled,
      );

      if (response.statusCode != 200) {
        throw Exception(
          'Could not update tour notifications',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _tourNotificationsEnabled =
              oldValue;
        });

        _showError();
      }
    } finally {
      if (mounted) {
        setState(() {
          _savingTour = false;
        });
      }
    }
  }

  Future<void> _setGuideBookingNotifications(
    bool enabled,
  ) async {
    if (_savingGuideBooking) return;

    final oldValue =
        _guideBookingNotificationsEnabled;

    setState(() {
      _guideBookingNotificationsEnabled =
          enabled;
      _savingGuideBooking = true;
    });

    try {
      final token = await _accessToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          'Missing access token',
        );
      }

      final response =
          await _auth
              .updateNotificationPreferences(
        token,
        guideBookingNotificationsEnabled:
            enabled,
      );

      if (response.statusCode != 200) {
        throw Exception(
          'Could not update guide notifications',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _guideBookingNotificationsEnabled =
              oldValue;
        });

        _showError();
      }
    } finally {
      if (mounted) {
        setState(() {
          _savingGuideBooking = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Directionality(
      textDirection:
          _isArabic
              ? TextDirection.rtl
              : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(
          backgroundColor: palette.background,
          elevation: 0,
          title: Text(
            _t(
              'Notifications',
              'الإشعارات',
            ),
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        body:
            _loading
                ? const Center(
                    child:
                        CircularProgressIndicator(),
                  )
                : ListView(
                    padding:
                        const EdgeInsets.all(20),
                    children: [
                      if (_isCustomer) ...[
                        _notificationTile(
                          icon:
                              Icons
                                  .receipt_long_rounded,
                          title: _t(
                            'Order Notifications',
                            'إشعارات الطلبات',
                          ),
                          subtitle: _t(
                            'Receive updates when your order status changes',
                            'استلم إشعارًا عند تغيير حالة طلبك',
                          ),
                          value:
                              _orderNotificationsEnabled,
                          saving: _savingOrder,
                          onChanged:
                              _setOrderNotifications,
                        ),

                        const SizedBox(
                          height: 14,
                        ),

                        _notificationTile(
                          icon:
                              Icons.tour_rounded,
                          title: _t(
                            'Tour & Guide Notifications',
                            'إشعارات الجولات والمرشد',
                          ),
                          subtitle: _t(
                            'Receive updates about guide bookings, tours and payments',
                            'استلم إشعارات حول الحجوزات والجولات والمدفوعات',
                          ),
                          value:
                              _tourNotificationsEnabled,
                          saving: _savingTour,
                          onChanged:
                              _setTourNotifications,
                        ),
                      ],

                      if (_isGuide)
                        _notificationTile(
                          icon:
                              Icons
                                  .notifications_active_rounded,
                          title: _t(
                            'Booking & Group Tour Notifications',
                            'إشعارات الحجوزات والجولات الجماعية',
                          ),
                          subtitle: _t(
                            'Receive notifications for new bookings and new group tour members',
                            'استلم إشعارات عند وجود حجز جديد أو انضمام عضو جديد لجولة جماعية',
                          ),
                          value:
                              _guideBookingNotificationsEnabled,
                          saving:
                              _savingGuideBooking,
                          onChanged:
                              _setGuideBookingNotifications,
                        ),
                    ],
                  ),
      ),
    );
  }

  Widget _notificationTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required bool saving,
    required ValueChanged<bool> onChanged,
  }) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius:
            BorderRadius.circular(20),
        border: Border.all(
          color: palette.borderLight,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: palette.surfaceMuted,
              borderRadius:
                  BorderRadius.circular(16),
            ),
            child: Icon(
              icon,
              color: palette.textPrimary,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color:
                        palette.textPrimary,
                    fontSize: 15,
                    fontWeight:
                        FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  subtitle,
                  style: TextStyle(
                    color:
                        palette.textSecondary,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          if (saving)
            const SizedBox(
              width: 22,
              height: 22,
              child:
                  CircularProgressIndicator(
                strokeWidth: 2,
              ),
            )
          else
            Switch(
              value: value,
              onChanged: onChanged,
            ),
        ],
      ),
    );
  }
}