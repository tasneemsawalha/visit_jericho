import 'package:flutter/material.dart';

import '../../../data/admin_service.dart';
import '../admin_theme.dart';
import '../widgets/admin_widgets.dart';

class AdminUsersSection extends StatefulWidget {
  final String token;
  final String destinationSlug;

  const AdminUsersSection({
    super.key,
    required this.token,
    required this.destinationSlug,
  });

  @override
  State<AdminUsersSection> createState() =>
      _AdminUsersSectionState();
}

class _AdminUsersSectionState
    extends State<AdminUsersSection> {
  final _admin = AdminService();

  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AdminUsersSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.destinationSlug != widget.destinationSlug) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final resp =
          await _admin.listUsers(
            widget.token,
            destinationSlug: widget.destinationSlug,
          );

      if (!mounted) return;

      if (resp.statusCode == 200 &&
          resp.data is Map) {
        setState(() {
          _items =
              (resp.data['users'] as List? ?? [])
                  .whereType<Map>()
                  .map(
                    (e) =>
                        Map<String, dynamic>.from(e),
                  )
                  .toList();

          _loading = false;
        });
      } else {
        setState(() {
          _error = (resp.data is Map
                      ? resp.data['error']
                      : null)
                  ?.toString() ??
              'Load failed';

          _loading = false;
        });
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _changeRole(
    Map<String, dynamic> user,
  ) async {
    final roles = [
      'visitor',
      'student',
      'family',
      'admin',
       'vendor',
    ];

    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: AdminTheme.surface,
        title: Text(
          'Role for ${user['email']}',
          style: const TextStyle(
            color: AdminTheme.textPrimary,
            fontSize: 14,
          ),
        ),
        children: roles
            .map(
              (role) => SimpleDialogOption(
                onPressed: () {
                  Navigator.pop(ctx, role);
                },
                child: Text(
                  role,
                  style: AdminTheme.fieldTextStyle,
                ),
              ),
            )
            .toList(),
      ),
    );

    if (picked == null) return;

    final response = await _admin.updateUser(
      widget.token,
      user['id'].toString(),
      {
        'role': picked,
      },
    );

    if (!mounted) return;

    if (response.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'User role updated successfully.',
          ),
        ),
      );

      await _load();
      return;
    }

    final message = response.data is Map
        ? response.data['error']?.toString()
        : null;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message ?? 'Could not update user role.',
        ),
      ),
    );
  }
bool _isCurrentlyBanned(dynamic bannedUntil) {
  final text = bannedUntil?.toString().trim() ?? '';

  if (text.isEmpty) {
    return false;
  }

  final date = DateTime.tryParse(text);

  if (date == null) {
    return false;
  }

  return date.isAfter(DateTime.now());
}

Future<String?> _pickBanDuration() {
  final durations = <String, String>{
    '24h': 'One day',
    '168h': 'One week',
    '720h': 'One month',
    '8760h': 'One year',
    '876000h': 'Permanent ban',
  };

  return showDialog<String>(
    context: context,
    builder: (dialogContext) {
      return SimpleDialog(
        backgroundColor: AdminTheme.surface,
        title: const Text(
          'Select ban duration',
          style: TextStyle(
            color: AdminTheme.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        children: durations.entries.map((entry) {
          return SimpleDialogOption(
            onPressed: () {
              Navigator.pop(
                dialogContext,
                entry.key,
              );
            },
            child: Row(
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  color: Colors.red,
                ),
                const SizedBox(width: 12),
                Text(
                  entry.value,
                  style: AdminTheme.fieldTextStyle,
                ),
              ],
            ),
          );
        }).toList(),
      );
    },
  );
}

Future<void> _banUser(
  Map<String, dynamic> user,
) async {
  final profileId =
      user['id']?.toString().trim() ?? '';

  if (profileId.isEmpty) {
    return;
  }

  final duration = await _pickBanDuration();

  if (duration == null || !mounted) {
    return;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: AdminTheme.surface,
        title: const Text(
          'Ban User',
          style: TextStyle(
            color: AdminTheme.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Are you sure you want to ban '
          '${user['email'] ?? 'this user'}?',
          style: const TextStyle(
            color: AdminTheme.textPrimary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(
              Icons.block_rounded,
            ),
            label: const Text('Ban User'),
          ),
        ],
      );
    },
  );

  if (confirmed != true || !mounted) {
    return;
  }

  final response = await _admin.banUser(
    widget.token,
    profileId,
    duration,
  );

  if (!mounted) {
    return;
  }

  if (response.statusCode == 200) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'User banned successfully.',
        ),
      ),
    );

    await _showUserDetails(user);
    return;
  }

  final message = response.data is Map
      ? response.data['error']?.toString()
      : null;

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        message ?? 'Could not ban user.',
      ),
    ),
  );
}

Future<void> _unbanUser(
  Map<String, dynamic> user,
) async {
  final profileId =
      user['id']?.toString().trim() ?? '';

  if (profileId.isEmpty) {
    return;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: AdminTheme.surface,
        title: const Text(
          'Unban User',
          style: TextStyle(
            color: AdminTheme.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Do you want to remove the ban from '
          '${user['email'] ?? 'this user'}?',
          style: const TextStyle(
            color: AdminTheme.textPrimary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            style: FilledButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(
              Icons.lock_open_rounded,
            ),
            label: const Text('Unban User'),
          ),
        ],
      );
    },
  );

  if (confirmed != true || !mounted) {
    return;
  }

  final response = await _admin.unbanUser(
    widget.token,
    profileId,
  );

  if (!mounted) {
    return;
  }

  if (response.statusCode == 200) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'User unbanned successfully.',
        ),
      ),
    );

    await _showUserDetails(user);
    return;
  }

  final message = response.data is Map
      ? response.data['error']?.toString()
      : null;

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        message ?? 'Could not unban user.',
      ),
    ),
  );
}
 Future<void> _showUserDetails(
  Map<String, dynamic> selectedUser,
) async {
  final profileId =
      selectedUser['id']?.toString().trim() ?? '';

  if (profileId.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'User ID is missing.',
        ),
      ),
    );

    return;
  }

  final response = await _admin.getUserDetails(
    widget.token,
    profileId,
  );

  if (!mounted) {
    return;
  }

  if (response.statusCode != 200 ||
      response.data is! Map) {
    final message = response.data is Map
        ? response.data['error']?.toString()
        : null;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message ??
              'Could not load user details.',
        ),
      ),
    );

    return;
  }

  final body = Map<String, dynamic>.from(
    response.data as Map,
  );

  final user = _asMap(body['user']);
  final auth = _asMap(body['auth']);

  final role = (
    user?['role'] ??
        selectedUser['role'] ??
        ''
  ).toString().toLowerCase();

  final bannedUntil = auth?['bannedUntil'];

  final isBanned =
      _isCurrentlyBanned(bannedUntil);

  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: AdminTheme.surface,
        insetPadding: const EdgeInsets.all(20),
        titlePadding: const EdgeInsets.fromLTRB(
          24,
          20,
          16,
          8,
        ),
        contentPadding:
            const EdgeInsets.fromLTRB(
          24,
          10,
          24,
          10,
        ),
        actionsPadding:
            const EdgeInsets.fromLTRB(
          16,
          6,
          16,
          14,
        ),
        title: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AdminTheme.accent
                    .withOpacity(0.14),
                borderRadius:
                    BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.person_search_rounded,
                color: AdminTheme.accent,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'User Details',
                style: TextStyle(
                  color:
                      AdminTheme.textPrimary,
                  fontSize: 20,
                  fontWeight:
                      FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 760,
          height: 610,
          child: _buildUserDetails(body),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            child: const Text('Close'),
          ),

          // الأدمن لا يمكن حظره من هذه الشاشة.
          if (role != 'admin')
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.pop(dialogContext);

                if (isBanned) {
                  await _unbanUser(
                    selectedUser,
                  );
                } else {
                  await _banUser(
                    selectedUser,
                  );
                }
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: isBanned
                    ? Colors.green
                    : Colors.red,
                side: BorderSide(
                  color: isBanned
                      ? Colors.green
                      : Colors.red,
                ),
              ),
              icon: Icon(
                isBanned
                    ? Icons.lock_open_rounded
                    : Icons.block_rounded,
              ),
              label: Text(
                isBanned
                    ? 'Unban User'
                    : 'Ban User',
              ),
            ),

          FilledButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);

              _changeRole(
                selectedUser,
              );
            },
            icon: const Icon(
              Icons.manage_accounts_rounded,
            ),
            label: const Text(
              'Change Role',
            ),
          ),
        ],
      );
    },
  );
}

  Widget _buildUserDetails(
    Map<String, dynamic> body,
  ) {
    final user = _asMap(body['user']);
    final auth = _asMap(body['auth']);
    final preferences = _asMap(body['preferences']);
    final statistics = _asMap(body['statistics']);

    final favoriteLandmarks =
        _asMapList(body['favoriteLandmarks']);

    final favoriteProducts =
        _asMapList(body['favoriteProducts']);

    final tripPlans =
        _asMapList(body['tripPlans']);

    final reviews =
        _asMapList(body['reviews']);

    final warnings =
        _asMapList(body['warnings']);

    final fullName =
        _displayValue(user?['full_name']);

    final email = _displayValue(
      user?['email'] ?? auth?['email'],
    );

    final role =
        _displayValue(user?['role']);

    final isVendor =
        (user?['role'] ?? '')
            .toString()
            .trim()
            .toLowerCase() ==
        'vendor';

    return Scrollbar(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(right: 8),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            _userHeader(
              fullName: fullName,
              email: email,
              role: role,
            ),

            const SizedBox(height: 16),

            // These statistics are hidden for vendor accounts.
            if (!isVendor) ...[
              _statisticsGrid(statistics),
              const SizedBox(height: 18),
            ],

            // Personal information appears for every role.
            _detailsSection(
              title: 'Personal Information',
              icon: Icons.badge_outlined,
              children: [
                _detailRow(
                  'Full name',
                  user?['full_name'],
                ),
                _detailRow(
                  'Email',
                  user?['email'] ??
                      auth?['email'],
                ),
                _detailRow(
                  'Role',
                  user?['role'],
                ),
                _detailRow(
                  'Phone',
                  user?['phone'] ??
                      auth?['phone'],
                ),
                _detailRow(
                  'City',
                  user?['city'],
                ),
                _detailRow(
                  'Country',
                  user?['country'],
                ),
                _detailRow(
                  'Date of birth',
                  user?['date_of_birth'],
                ),
                _detailRow(
                  'Preferred language',
                  user?['preferred_language'],
                ),
                _detailRow(
                  'Profile created',
                  _formatDate(
                    user?['created_at'],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Account activity also appears for every role,
            // including vendor accounts.
            _detailsSection(
              title: 'Account Activity',
              icon: Icons.security_rounded,
              children: [
                _detailRow(
                  'Account status',
                  _isCurrentlyBanned(
                    auth?['bannedUntil'],
                  )
                      ? 'Banned'
                      : 'Active',
                ),
                _detailRow(
                  'Email confirmed',
                  _yesNo(
                    auth?['emailConfirmedAt'],
                  ),
                ),
                _detailRow(
                  'Phone confirmed',
                  _yesNo(
                    auth?['phoneConfirmedAt'],
                  ),
                ),
                _detailRow(
                  'Last sign in',
                  _formatDate(
                    auth?['lastSignInAt'],
                  ),
                ),
                _detailRow(
                  'Auth account created',
                  _formatDate(
                    auth?['createdAt'],
                  ),
                ),
                _detailRow(
                  'Banned until',
                  _isCurrentlyBanned(
                    auth?['bannedUntil'],
                  )
                      ? _formatDate(
                          auth?['bannedUntil'],
                        )
                      : 'Not banned',
                ),
              ],
            ),

            // All remaining sections are hidden for vendor accounts.
            if (!isVendor) ...[
              const SizedBox(height: 14),

              _detailsSection(
                title: 'Planning Preferences',
                icon: Icons.tune_rounded,
                children: preferences == null
                    ? [
                        _emptyText(
                          'No planning preferences saved.',
                        ),
                      ]
                    : [
                        _detailRow(
                          'Duration',
                          preferences[
                              'preferred_duration'],
                        ),
                        _detailRow(
                          'Budget',
                          preferences[
                              'preferred_budget'],
                        ),
                        _detailRow(
                          'Trip type',
                          preferences[
                              'preferred_trip_type'],
                        ),
                        _detailRow(
                          'Pace',
                          preferences[
                              'preferred_pace'],
                        ),
                        _detailRow(
                          'Interests',
                          preferences[
                              'interest_slugs'],
                        ),
                        _detailRow(
                          'Updated',
                          _formatDate(
                            preferences[
                                'updated_at'],
                          ),
                        ),
                      ],
              ),

              const SizedBox(height: 14),

              _detailsSection(
                title:
                    'Favorite Landmarks (${favoriteLandmarks.length})',
                icon: Icons.favorite_rounded,
                children:
                    favoriteLandmarks.isEmpty
                        ? [
                            _emptyText(
                              'No favorite landmarks.',
                            ),
                          ]
                        : favoriteLandmarks
                            .map(
                              _favoriteLandmarkRow,
                            )
                            .toList(),
              ),

              const SizedBox(height: 14),

              _detailsSection(
                title:
                    'Favorite Products (${favoriteProducts.length})',
                icon:
                    Icons.shopping_bag_rounded,
                children:
                    favoriteProducts.isEmpty
                        ? [
                            _emptyText(
                              'No favorite products.',
                            ),
                          ]
                        : favoriteProducts
                            .map(
                              _favoriteProductRow,
                            )
                            .toList(),
              ),

              const SizedBox(height: 14),

              _detailsSection(
                title:
                    'Saved Plans (${tripPlans.length})',
                icon: Icons.bookmark_rounded,
                children: tripPlans.isEmpty
                    ? [
                        _emptyText(
                          'No saved plans.',
                        ),
                      ]
                    : tripPlans
                        .map(_tripPlanRow)
                        .toList(),
              ),

              const SizedBox(height: 14),

              _detailsSection(
                title:
                    'Reviews (${reviews.length})',
                icon: Icons.reviews_rounded,
                children: reviews.isEmpty
                    ? [
                        _emptyText(
                          'No reviews submitted.',
                        ),
                      ]
                    : reviews
                        .map(_reviewRow)
                        .toList(),
              ),

              if (warnings.isNotEmpty) ...[
                const SizedBox(height: 14),
                _detailsSection(
                  title: 'Loading Warnings',
                  icon:
                      Icons.warning_amber_rounded,
                  children: warnings
                      .map(
                        (warning) =>
                            _recordTile(
                          icon: Icons
                              .warning_amber_rounded,
                          title:
                              _displayValue(
                            warning['section'],
                          ),
                          subtitle:
                              _displayValue(
                            warning['error'],
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _userHeader({
    required String fullName,
    required String email,
    required String role,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color:
            AdminTheme.accent.withOpacity(0.1),
        borderRadius:
            BorderRadius.circular(18),
        border: Border.all(
          color:
              AdminTheme.accent.withOpacity(0.25),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
              color: AdminTheme.accent,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.person_rounded,
              color: Colors.white,
              size: 32,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  fullName,
                  style: const TextStyle(
                    color:
                        AdminTheme.textPrimary,
                    fontSize: 18,
                    fontWeight:
                        FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  style: const TextStyle(
                   color: Colors.black87,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color:
                  AdminTheme.accent.withOpacity(
                0.18,
              ),
              borderRadius:
                  BorderRadius.circular(999),
            ),
            child: Text(
              role,
              style: const TextStyle(
                color: AdminTheme.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statisticsGrid(
    Map<String, dynamic>? statistics,
  ) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
      _statCard(
  'Landmarks',
  statistics?['favoriteLandmarks'],
  Icons.landscape_rounded,
  labelIcon: Icons.favorite_rounded,
),
_statCard(
  'Products',
  statistics?['favoriteProducts'],
  Icons.shopping_bag_rounded,
  labelIcon: Icons.favorite_rounded,
),
        _statCard(
          'Saved plans',
          statistics?['savedPlans'],
          Icons.bookmark_rounded,
        ),
        _statCard(
          'Reviews',
          statistics?['reviews'],
          Icons.reviews_rounded,
        ),
        _statCard(
          'Generated plans',
          statistics?['generatedPlans'],
          Icons.auto_awesome_rounded,
        ),
      ],
    );
  }

Widget _statCard(
  String label,
  dynamic value,
  IconData icon, {
  IconData? labelIcon,
}) {
  return Container(
    width: 140,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AdminTheme.accent.withOpacity(0.06),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: AdminTheme.accent.withOpacity(0.18),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AdminTheme.accent.withOpacity(0.13),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: AdminTheme.accent,
                size: 19,
              ),
            ),
            const Spacer(),
            Text(
              _displayValue(value),
              style: const TextStyle(
                color: AdminTheme.textPrimary,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
  children: [
    if (labelIcon != null) ...[
      Icon(
        labelIcon,
        color: AdminTheme.accent,
        size: 14,
      ),
      const SizedBox(width: 5),
    ],
    Expanded(
      child: Text(
        label,
        style: TextStyle(
          color: AdminTheme.textPrimary.withOpacity(0.72),
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  ],
),
      ],
    ),
  );
}

  Widget _detailsSection({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(16),
        border: Border.all(
          color: AdminTheme.accent.withOpacity(0.16),
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: AdminTheme.accent,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color:
                      AdminTheme.textPrimary,
                  fontSize: 15,
                  fontWeight:
                      FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _detailRow(
  String label,
  dynamic value,
) {
  return Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(
      horizontal: 14,
      vertical: 12,
    ),
    decoration: BoxDecoration(
      color: AdminTheme.accent.withOpacity(0.035),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: AdminTheme.accent.withOpacity(0.10),
      ),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 170,
          child: Text(
            label,
            style: const TextStyle(
              color: AdminTheme.accent,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: Text(
            _displayValue(value),
            style: const TextStyle(
              color: AdminTheme.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

  Widget _favoriteLandmarkRow(
    Map<String, dynamic> row,
  ) {
    final landmark =
        _asMap(row['landmarks']);

    final title = _displayValue(
      landmark?['title_en'] ??
          landmark?['title_ar'] ??
          row['landmark_id'],
    );

    final subtitleParts = <String>[
      if (_displayValue(
            landmark?['title_ar'],
          ) !=
          '—')
        _displayValue(
          landmark?['title_ar'],
        ),
      if (_displayValue(
            landmark?['category'],
          ) !=
          '—')
        _displayValue(
          landmark?['category'],
        ),
      if (_formatDate(row['created_at']) !=
          '—')
        'Saved ${_formatDate(row['created_at'])}',
    ];

    return _recordTile(
      icon: Icons.location_on_rounded,
      title: title,
      subtitle: subtitleParts.join(' • '),
    );
  }

 Widget _favoriteProductRow(
  Map<String, dynamic> row,
) {
  final product =
      _asMap(row['vendor_products']) ??
      _asMap(row['products']);

  final productName = _displayValue(
    product?['name_en'] ??
        product?['name_ar'] ??
        product?['name'] ??
        product?['title_en'] ??
        product?['title'] ??
        row['product_id'],
  );

  final price = product?['price'];
  final currency =
      product?['currency']?.toString().trim() ?? '';

  final subtitleParts = <String>[
    if (price != null)
      '$price${currency.isNotEmpty ? ' $currency' : ''}',
    'Saved ${_formatDate(row['created_at'])}',
  ];

  return _recordTile(
    icon: Icons.shopping_bag_rounded,
    title: productName,
    subtitle: subtitleParts.join(' • '),
  );
}

  Widget _tripPlanRow(
    Map<String, dynamic> plan,
  ) {
    return _recordTile(
      icon: Icons.route_rounded,
      title: _displayValue(
        plan['title'],
      ),
      subtitle: [
        if (_displayValue(plan['notes']) !=
            '—')
          _displayValue(plan['notes']),
        if (_formatDate(plan['created_at']) !=
            '—')
          'Saved ${_formatDate(plan['created_at'])}',
      ].join(' • '),
    );
  }

  Widget _reviewRow(
    Map<String, dynamic> review,
  ) {
    final landmark =
        _asMap(review['landmarks']);

    final landmarkTitle = _displayValue(
      landmark?['title_en'] ??
          landmark?['title_ar'] ??
          review['landmark_id'],
    );

    final rating =
        _displayValue(review['rating']);

    final comment =
        _displayValue(review['comment']);

    return _recordTile(
      icon: Icons.star_rounded,
      title:
          '$rating / 5 — $landmarkTitle',
      subtitle: [
        if (comment != '—') comment,
        if (_formatDate(
              review['created_at'],
            ) !=
            '—')
          _formatDate(
            review['created_at'],
          ),
      ].join(' • '),
    );
  }

  Widget _recordTile({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      width: double.infinity,
      margin:
          const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.12),
        borderRadius:
            BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: AdminTheme.accent,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color:
                        AdminTheme.textPrimary,
                    fontSize: 12,
                    fontWeight:
                        FontWeight.w700,
                  ),
                ),
                if (subtitle.isNotEmpty &&
                    subtitle != '—') ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 10,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyText(String text) {
    return Padding(
      padding:
          const EdgeInsets.symmetric(
        vertical: 8,
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _messageState({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize:
              MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: AdminTheme.accent,
              size: 52,
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color:
                    AdminTheme.textPrimary,
                fontSize: 16,
                fontWeight:
                    FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white60,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Map<String, dynamic>? _asMap(
    dynamic value,
  ) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return null;
  }

  List<Map<String, dynamic>> _asMapList(
    dynamic value,
  ) {
    return (value as List? ?? [])
        .whereType<Map>()
        .map(
          (item) =>
              Map<String, dynamic>.from(item),
        )
        .toList();
  }

  String _displayValue(dynamic value) {
    if (value == null) return 'Not provided';

    if (value is List) {
      if (value.isEmpty) return 'Not provided';

      return value
          .map((item) => item.toString())
          .join(', ');
    }

    final text = value.toString().trim();

    return text.isEmpty ? '—' : text;
  }

  String _formatDate(dynamic value) {
    if (value == null) return '—';

    final date =
        DateTime.tryParse(value.toString());

    if (date == null) {
      return _displayValue(value);
    }

    final local = date.toLocal();

    final year =
        local.year.toString().padLeft(4, '0');

    final month =
        local.month.toString().padLeft(2, '0');

    final day =
        local.day.toString().padLeft(2, '0');

    final hour =
        local.hour.toString().padLeft(2, '0');

    final minute =
        local.minute.toString().padLeft(2, '0');

    return '$year-$month-$day $hour:$minute';
  }

  String _yesNo(dynamic value) {
    if (value == null ||
        value.toString().trim().isEmpty) {
      return 'No';
    }

    return 'Yes';
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffoldBody(
      title: 'Users',
      subtitle:
          'View user details and manage roles.',
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(
                color: AdminTheme.accent,
              ),
            )
          : Column(
              children: [
                if (_error != null)
                  AdminErrorBanner(
                    message: _error!,
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    color: AdminTheme.accent,
                    child: ListView.builder(
                      itemCount: _items.length,
                      itemBuilder: (_, index) {
                        final item =
                            _items[index];

                        return AdminListTileCard(
                          title: item['full_name']
                                  ?.toString() ??
                              item['email']
                                  ?.toString() ??
                              '',
                          subtitle: item['email']
                              ?.toString(),
                          trailing: item['role']
                              ?.toString(),

                          // الضغط على المستخدم يعرض التفاصيل.
                          onTap: () {
                            _showUserDetails(
                              item,
                            );
                          },

                          // القلم يبقى لتغيير الدور.
                          onEdit: () {
                            _changeRole(
                              item,
                            );
                          },
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}