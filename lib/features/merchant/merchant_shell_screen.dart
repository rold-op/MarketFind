import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'merchant_dashboard_screen.dart';
import 'merchant_inventory_screen.dart';
import 'merchant_profile_screen.dart';

class MerchantShellScreen extends StatefulWidget {
  const MerchantShellScreen({super.key});

  @override
  State<MerchantShellScreen> createState() => _MerchantShellScreenState();
}

class _MerchantShellScreenState extends State<MerchantShellScreen> {
  int _currentIndex = 0;

  void _switchTab(int index) {
    if (index < 0 || index > 2 || index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  Widget _buildCurrentPage() {
    switch (_currentIndex) {
      case 1:
        return const MerchantInventoryScreen();
      case 2:
        return const MerchantProfileScreen();
      case 0:
      default:
        return MerchantDashboardScreen(onSwitchTab: _switchTab);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barColor = isDark ? const Color(0xFF18161C) : AppColors.pureWhite;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.darkNavy;

    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != 0) {
          setState(() => _currentIndex = 0);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: barColor,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          title: Row(
            children: [
              const Icon(
                Icons.location_on_rounded,
                color: AppColors.primaryMaroon,
                size: 22,
              ),
              const SizedBox(width: 6),
              Text(
                'MARKET',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: primaryText,
                  letterSpacing: 0.4,
                ),
              ),
              const Text(
                'Find',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryMaroon,
                ),
              ),
            ],
          ),
        ),
        body: _buildCurrentPage(),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: _switchTab,
          backgroundColor: barColor,
          indicatorColor:
              isDark ? const Color(0xFF3A1A24) : AppColors.lightPinkBlush,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(
                Icons.dashboard_rounded,
                color: AppColors.primaryMaroon,
              ),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(
                Icons.inventory_2_rounded,
                color: AppColors.primaryMaroon,
              ),
              label: 'Inventory',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(
                Icons.person_rounded,
                color: AppColors.primaryMaroon,
              ),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
