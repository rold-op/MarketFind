import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../l10n/locale_controller.dart';
import '../../providers/app_providers.dart';
import '../../providers/chat_providers.dart';
import '../../providers/discovery_providers.dart';
import '../../widgets/animated_section_switcher.dart';
import '../../widgets/marketfind_logo.dart';
import '../../widgets/state_views.dart';
import '../chat/chat_inbox_screen.dart';
import 'nearby_stores_screen.dart';
import 'product_search_screen.dart';
import 'shopper_home_screen.dart';
import 'shopper_profile_screen.dart';
import '../../widgets/app_icon.dart';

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
    ChatInboxScreen(isMerchant: false),
    ShopperProfileScreen(),
  ];

  int _tabIndex = 0;

  void _selectTab(int index) {
    if (index < 0 || index >= _pages.length || index == _tabIndex) return;
    setState(() => _tabIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(chatRealtimeListenerProvider);
    final isOnline = ref.watch(isOnlineProvider).valueOrNull ?? true;
    final unreadChats = ref.watch(chatUnreadCountProvider(false));
    final strings = ref.watch(appStringsProvider);
    final info = ResponsiveInfo.of(context);
    final destinations = [
      AdaptiveNavDestination(
        icon: AppIconGlyph.home,
        activeIcon: AppIconGlyph.homeActive,
        label: strings.home,
      ),
      AdaptiveNavDestination(
        icon: AppIconGlyph.search,
        activeIcon: AppIconGlyph.search,
        label: strings.search,
      ),
      AdaptiveNavDestination(
        icon: AppIconGlyph.shop,
        activeIcon: AppIconGlyph.shopWindow,
        label: strings.get('stores'),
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
        label: strings.get('account'),
      ),
    ];

    return PopScope(
      canPop: _tabIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tabIndex != 0) {
          setState(() => _tabIndex = 0);
        }
      },
      child: ResponsiveAdaptiveScaffold(
        selectedIndex: _tabIndex,
        onDestinationSelected: _selectTab,
        destinations: destinations,
        useFloatingPillBottomBar: true,
        extendBodyOnCompact: true,
        brandHeader: info.usePersistentDrawer || info.width >= 960
            ? const MarketFindLogo(iconSize: 22)
            : const MarketFindLogo(iconSize: 24, showWordmark: false),
        topBanner: !isOnline
            ? SafeArea(
                bottom: false,
                child: OfflineBanner(
                  onRetry: () {
                    ref.invalidate(categoriesProvider);
                    ref.invalidate(featuredProductsProvider);
                    ref.invalidate(nearbyStoresProvider);
                  },
                ),
              )
            : null,
        body: AnimatedSectionStack(index: _tabIndex, children: _pages),
      ),
    );
  }
}
