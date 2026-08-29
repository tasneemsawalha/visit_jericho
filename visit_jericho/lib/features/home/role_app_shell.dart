import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/role_side_menu.dart';
import '../../core/app_palette.dart';
import '../../core/role_theme_extension.dart';
import '../../design_system/premium_bottom_nav.dart';
import '../auth/auth_locale.dart';
import '../chat/ai_chat_page.dart';
import '../profile/profile_page.dart';
import '../visits/trip_planner_page.dart';
import '../visits/visit_hub_page.dart';
import '../../shared/role_config.dart';
import '../../shared/role_shell_tab_provider.dart';
import 'role_dashboard_page.dart';

class RoleAppShell extends ConsumerStatefulWidget {
  final String role;
  final int initialTab;

  const RoleAppShell({
    super.key,
    required this.role,
    this.initialTab = 0,
  });

  @override
  ConsumerState<RoleAppShell> createState() => _RoleAppShellState();
}

class _RoleAppShellState extends ConsumerState<RoleAppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey =
    GlobalKey<ScaffoldState>();
  
  late int _index;

  bool get _isArabic => ref.watch(authLanguageProvider) == AuthLanguage.ar;
  String _t(String en, String ar) => _isArabic ? ar : en;

  RoleExperience get _experience => experienceForRole(widget.role);

  @override
  void initState() {
    super.initState();
    _index = widget.initialTab.clamp(0, 4);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      ref.read(roleShellTabProvider.notifier).state = _index;
    });
  }


  void _onTabSelected(int value) {
    setState(() => _index = value);
    ref.read(roleShellTabProvider.notifier).state = value;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(roleShellTabProvider, (previous, next) {
      if (next != _index) {
        setState(() => _index = next);
      }
    });

    final accent = _experience.accentColor;
    final roleTheme = RoleTheme.forRole(widget.role);
    final palette = context.palette;
    final theme = Theme.of(context);

    return Theme(
      data: theme.copyWith(
        extensions: [roleTheme, palette],
      ),
      child: PopScope(
        canPop: false,
        child: Scaffold(
  key: _scaffoldKey,
  backgroundColor: palette.background,

  drawer: _isArabic
      ? null
      : RoleSideMenu(
          role: widget.role,
          isArabic: _isArabic,
        ),

  endDrawer: _isArabic
      ? RoleSideMenu(
          role: widget.role,
          isArabic: _isArabic,
        )
      : null,
          body: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(gradient: palette.heroGradient),
              ),
              Positioned(
                top: -40,
                right: -30,
                child: Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.06),
                  ),
                ),
              ),
              IndexedStack(
                index: _index,
                children: [
                  RoleDashboardPage(
                    experience: _experience,
                    embedInShell: true,
                  ),
                  VisitHubPage(embedInShell: true),
                  const TripPlannerPage(embedInShell: true),
                  const AiChatPage(embedInShell: true),
                  const ProfilePage(embedInShell: true),
                ],
              ),


  SafeArea(
  child: Align(
    alignment: _isArabic
        ? Alignment.topRight
        : Alignment.topLeft,
    child: Padding(
      padding: const EdgeInsets.only(
        top: 8,
        left: 12,
        right: 12,
      ),
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        elevation: 2,
        child: IconButton(
          onPressed: () {
            if (_isArabic) {
              _scaffoldKey.currentState?.openEndDrawer();
            } else {
              _scaffoldKey.currentState?.openDrawer();
            }
          },
          tooltip: _t(
            'Menu',
            'القائمة',
          ),
          icon: Icon(
            Icons.menu_rounded,
            color: accent,
          ),
        ),
      ),
    ),
  ),
),



            ],
          ),
          bottomNavigationBar: PremiumBottomNav(
            selectedIndex: _index,
            accent: accent,
            onSelected: _onTabSelected,
            items: [
              PremiumNavItem(
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: _t('Home', 'الرئيسية'),
              ),
              PremiumNavItem(
                icon: Icons.explore_outlined,
                selectedIcon: Icons.explore_rounded,
                label: _t('Hub', 'المركز'),
              ),
              PremiumNavItem(
                icon: Icons.map_outlined,
                selectedIcon: Icons.map_rounded,
                label: _t('Map', 'الخريطة'),
              ),
              PremiumNavItem(
                icon: Icons.auto_awesome_outlined,
                selectedIcon: Icons.auto_awesome_rounded,
                label: _t('Guide', 'المرشد'),
              ),
              PremiumNavItem(
                icon: Icons.person_outline_rounded,
                selectedIcon: Icons.person_rounded,
                label: _t('Profile', 'حسابي'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
