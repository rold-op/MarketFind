import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/app_providers.dart';
import '../../providers/discovery_providers.dart';
import '../../widgets/state_views.dart';
import 'nearby_stores_screen.dart';
import 'product_search_screen.dart';
import 'shopper_home_screen.dart';
import 'shopper_profile_screen.dart';

class _ShellNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _ShellNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

class ShopperShellScreen extends ConsumerStatefulWidget {
  const ShopperShellScreen({super.key});

  @override
  ConsumerState<ShopperShellScreen> createState() => _ShopperShellScreenState();
}

class _ShopperShellScreenState extends ConsumerState<ShopperShellScreen> {
  static const List<Widget> _pages = [
    ShopperHomeScreen(),
    ProductSearchScreen(),
    NearbyStoresScreen(),
    ShopperProfileScreen(),
  ];

  static const List<_ShellNavItem> _navItems = [
    _ShellNavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Home',
    ),
    _ShellNavItem(
      icon: Icons.search_rounded,
      activeIcon: Icons.search_rounded,
      label: 'Search',
    ),
    _ShellNavItem(
      icon: Icons.storefront_outlined,
      activeIcon: Icons.storefront_rounded,
      label: 'Stores',
    ),
    _ShellNavItem(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Account',
    ),
  ];

  int _tabIndex = 0;

  void _selectTab(int index) {
    if (index < 0 || index >= _pages.length || index == _tabIndex) return;
    setState(() => _tabIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final isOnline = ref.watch(isOnlineProvider).valueOrNull ?? true;

    return PopScope(
      canPop: _tabIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tabIndex != 0) {
          setState(() => _tabIndex = 0);
        }
      },
      child: Scaffold(
        extendBody: true,
        body: Column(
          children: [
            if (!isOnline)
              SafeArea(
                bottom: false,
                child: OfflineBanner(
                  onRetry: () {
                    ref.invalidate(categoriesProvider);
                    ref.invalidate(featuredProductsProvider);
                    ref.invalidate(nearbyStoresProvider);
                  },
                ),
              ),
            Expanded(
              child: IndexedStack(index: _tabIndex, children: _pages),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            height: 66,
            margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.lightGrey, width: 1.5),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(_navItems.length, (index) {
                final item = _navItems[index];
                return _SchemaPillNav(
                  icon: item.icon,
                  activeIcon: item.activeIcon,
                  label: item.label,
                  selected: _tabIndex == index,
                  onTap: () => _selectTab(index),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _SchemaPillNav extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SchemaPillNav({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(
          horizontal: selected ? 16 : 12,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryMaroon : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? activeIcon : icon,
              size: 20,
              color: selected ? AppColors.pureWhite : AppColors.darkNavy,
            ),
            if (selected) ...[
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.pureWhite,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
