import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'vendor_menu_controller.dart';
import '../../core/app_palette.dart';
import '../../design_system/premium_bottom_nav.dart';
import '../../shared/role_config.dart';
import '../auth/auth_locale.dart';
import '../profile/profile_page.dart';
import 'vendor_dashboard_page.dart';
import 'vendor_orders_page.dart';
import 'vendor_products_page.dart';
import 'vendor_reviews_page.dart';
import 'vendor_shop_page.dart';
import 'vendor_side_menu.dart';
import 'package:go_router/go_router.dart';
class VendorAppShell
    extends ConsumerStatefulWidget {
  final int initialTab;

  const VendorAppShell({
    super.key,
    this.initialTab = 0,
  });

  @override
  ConsumerState<VendorAppShell>
      createState() =>
          _VendorAppShellState();
}

class _VendorAppShellState
    extends ConsumerState<VendorAppShell> {
  

  late int _index;

  final _experience =
      experienceForRole('vendor');

  bool get _isArabic =>
      ref.watch(authLanguageProvider) ==
      AuthLanguage.ar;

  String _t(
    String en,
    String ar,
  ) {
    return _isArabic ? ar : en;
  }

  @override
  void initState() {
    super.initState();

    _index =
        widget.initialTab.clamp(0, 5).toInt();
  }

  @override
void didUpdateWidget(
  covariant VendorAppShell oldWidget,
) {
  super.didUpdateWidget(oldWidget);

  if (
    oldWidget.initialTab !=
    widget.initialTab
  ) {
    _index =
        widget.initialTab.clamp(0, 5).toInt();
  }
}

  void _selectTab(int value) {
  if (value < 0 || value > 5) {
    return;
  }

  setState(() {
    _index = value;
  });

  context.go(
    '/vendor?tab=$value',
  );
}

  @override
  Widget build(
    BuildContext context,
  ) {
    final palette =
        context.palette;

    final accent =
        _experience.accentColor;

    return Scaffold(
  key: vendorScaffoldKey,

      backgroundColor:
          palette.background,

      // بالإنجليزي تفتح القائمة من اليسار.
      drawer: _isArabic
          ? null
          : VendorSideMenu(
              isArabic: false,
              selectedIndex: _index,
              onSelectTab: _selectTab,
            ),

      // بالعربي تفتح القائمة من اليمين.
      endDrawer: _isArabic
          ? VendorSideMenu(
              isArabic: true,
              selectedIndex: _index,
              onSelectTab: _selectTab,
            )
          : null,

      body: IndexedStack(
        index: _index,
        children: const [
          VendorDashboardPage(),
          VendorShopPage(),
          VendorProductsPage(),
          VendorOrdersPage(),
          VendorReviewsPage(),
          ProfilePage(
            embedInShell: true,
          ),
        ],
      ),

      bottomNavigationBar:
          PremiumBottomNav(
        selectedIndex:
            _index,

        accent:
            accent,

        onSelected:
            _selectTab,

        items: [
          PremiumNavItem(
            icon:
                Icons.dashboard_outlined,
            selectedIcon:
                Icons.dashboard_rounded,
            label: _t(
              'Dashboard',
              'لوحة التحكم',
            ),
          ),

          PremiumNavItem(
            icon:
                Icons.storefront_outlined,
            selectedIcon:
                Icons.storefront_rounded,
            label: _t(
              'My Shop',
              'محلي',
            ),
          ),

          PremiumNavItem(
            icon:
                Icons.inventory_2_outlined,
            selectedIcon:
                Icons.inventory_2_rounded,
            label: _t(
              'Products',
              'المنتجات',
            ),
          ),

          PremiumNavItem(
            icon:
                Icons.receipt_long_outlined,
            selectedIcon:
                Icons.receipt_long_rounded,
            label: _t(
              'Orders',
              'الطلبات',
            ),
          ),

          PremiumNavItem(
            icon:
                Icons.star_outline_rounded,
            selectedIcon:
                Icons.star_rounded,
            label: _t(
              'Reviews',
              'التقييمات',
            ),
          ),

          PremiumNavItem(
            icon:
                Icons.person_outline_rounded,
            selectedIcon:
                Icons.person_rounded,
            label: _t(
              'Profile',
              'الملف',
            ),
          ),
        ],
      ),
    );
  }
}