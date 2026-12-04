import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../l10n/locale_controller.dart';
import '../../providers/chat_providers.dart';
import '../../widgets/animated_section_switcher.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/marketfind_logo.dart';
import '../chat/chat_inbox_screen.dart';
import 'merchant_dashboard_screen.dart';
import 'merchant_inventory_screen.dart';
import 'merchant_profile_screen.dart';

class MerchantShellScreen extends ConsumerStatefulWidget {
  const MerchantShellScreen({super.key});

  @override
  ConsumerState<MerchantShellScreen> createState() =>
      _MerchantShellScreenState();
}

class _MerchantShellScreenState extends ConsumerState<MerchantShellScreen> {
  int _currentIndex = 0;

  void _switchTab(int index) {
    if (index < 0 || index >= 4 || index == _currentIndex) {
      return;
    }
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(chatRealtimeListenerProvider);
    final unreadChats = ref.watch(chatUnreadCountProvider(true));
    final strings = ref.watch(appStringsProvider);
    final info = ResponsiveInfo.of(context);
    final destinations = [
      AdaptiveNavDestination(
        icon: AppIconGlyph.dashboard,
        activeIcon: AppIconGlyph.dashboardActive,
        label: strings.get('dashboard'),
      ),
      AdaptiveNavDestination(
        icon: AppIconGlyph.inventory,
        activeIcon: AppIconGlyph.inventoryActive,
        label: strings.get('inventory'),
      ),
      AdaptiveNavDestination(
        icon: AppIconGlyph.chat,
        activeIcon: AppIconGlyph.chatActive,
        label: 'Chat',
        badgeCount: unreadChats,
      ),
      AdaptiveNavDestination(
        icon: AppIconGlyph.person,
        activeIcon: AppIconGlyph.personActive,
        label: strings.profile,
      ),
    ];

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
        destinations: destinations,
        useFloatingPillBottomBar: true,
        extendBodyOnCompact: true,
        brandHeader: info.usePersistentDrawer || info.width >= 960
            ? const MarketFindLogo(iconSize: 22)
            : const MarketFindLogo(iconSize: 24, showWordmark: false),
        body: AnimatedSectionStack(
          index: _currentIndex,
          children: [
            MerchantDashboardScreen(onSwitchTab: _switchTab),
            const MerchantInventoryScreen(),
            const ChatInboxScreen(isMerchant: true),
            const MerchantProfileScreen(),
          ],
        ),
      ),
    );
  }
}
