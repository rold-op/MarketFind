import 'package:material_ui/material_ui.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../widgets/marketfind_logo.dart';
import 'merchant_dashboard_screen.dart';
import 'merchant_inventory_screen.dart';
import 'merchant_profile_screen.dart';

class MerchantShellScreen extends StatefulWidget {
  const MerchantShellScreen({super.key});

  @override
  State<MerchantShellScreen> createState() => _MerchantShellScreenState();
}

class _MerchantShellScreenState extends State<MerchantShellScreen> {
  static const List<AdaptiveNavDestination> _destinations = [
    AdaptiveNavDestination(
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard_rounded,
      label: 'Dashboard',
    ),
    AdaptiveNavDestination(
      icon: Icons.inventory_2_outlined,
      activeIcon: Icons.inventory_2_rounded,
      label: 'Inventory',
    ),
    AdaptiveNavDestination(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Profile',
    ),
  ];

  int _currentIndex = 0;

  void _switchTab(int index) {
    if (index < 0 || index >= _destinations.length || index == _currentIndex) {
      return;
    }
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barColor = isDark ? const Color(0xFF18161C) : AppColors.pureWhite;
    final info = ResponsiveInfo.of(context);

    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != 0) {
          setState(() => _currentIndex = 0);
        }
      },
      child: ResponsiveAdaptiveScaffold(
        selectedIndex: _currentIndex,
        onDestinationSelected: _switchTab,
        destinations: _destinations,
        appBar: info.useBottomNav
            ? AppBar(
                backgroundColor: barColor,
                elevation: 0,
                surfaceTintColor: Colors.transparent,
                automaticallyImplyLeading: false,
                title: const MarketFindLogo(iconSize: 22),
              )
            : null,
        brandHeader: info.usePersistentDrawer || info.width >= 960
            ? const MarketFindLogo(iconSize: 22)
            : const MarketFindLogo(iconSize: 24, showWordmark: false),
        body: IndexedStack(
          index: _currentIndex,
          children: [
            MerchantDashboardScreen(onSwitchTab: _switchTab),
            const MerchantInventoryScreen(),
            const MerchantProfileScreen(),
          ],
        ),
      ),
    );
  }
}
