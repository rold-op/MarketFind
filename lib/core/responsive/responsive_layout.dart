import 'dart:math' as math;
import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../../widgets/app_icon.dart';

/// Material Design 3 Window Size Classes mapped to logical width (dp).
enum WindowSizeClass {
  /// < 600 dp (Tiers A–D: flip covers & phones)
  compact,

  /// 600 – 839 dp (Tier E: unfolded foldables & compact mini tablets)
  medium,

  /// 840 – 1199 dp (Tier F: standard & mid-size tablets)
  expanded,

  /// >= 1200 dp (Tier G: large & ultra workstation tablets)
  large,
}

/// Seven physical Android device diagonal tiers mapped to logical viewport widths.
enum ScreenTier {
  /// Tier A: 3.4"–4.1" flip cover displays (~280–359 dp)
  ultraCompact,

  /// Tier B: 5.4"–6.1" compact slab phones (360–383 dp)
  compactPhone,

  /// Tier C: 6.2"–6.67" standard baseline phones (384–411 dp)
  standardPhone,

  /// Tier D: 6.7"–6.9" large & phablet phones (412–599 dp)
  largePhone,

  /// Tier E: 7.0"–8.8" unfolded foldables & mini tablets (600–839 dp)
  mediumTablet,

  /// Tier F: 9.7"–11.5" standard tablets (840–1199 dp)
  expandedTablet,

  /// Tier G: 12.0"–16.0" large & ultra workstation tablets (1200+ dp)
  largeTablet,
}

/// Immutable responsive metrics computed from the live viewport size and text scale.
class ResponsiveInfo {
  final double width;
  final double height;
  final double textScaleFactor;
  final WindowSizeClass windowClass;
  final ScreenTier tier;

  const ResponsiveInfo._({
    required this.width,
    required this.height,
    required this.textScaleFactor,
    required this.windowClass,
    required this.tier,
  });

  factory ResponsiveInfo.of(BuildContext context) {
    final media = MediaQuery.of(context);
    return ResponsiveInfo.fromSize(
      media.size,
      textScaleFactor: media.textScaler.scale(1.0),
    );
  }

  factory ResponsiveInfo.fromConstraints(
    BoxConstraints constraints,
    BuildContext context,
  ) {
    final media = MediaQuery.of(context);
    final w = constraints.hasBoundedWidth && constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : media.size.width;
    final h = constraints.hasBoundedHeight && constraints.maxHeight.isFinite
        ? constraints.maxHeight
        : media.size.height;
    return ResponsiveInfo.fromSize(
      Size(w, h),
      textScaleFactor: media.textScaler.scale(1.0),
    );
  }

  factory ResponsiveInfo.fromSize(
    Size size, {
    double textScaleFactor = 1.0,
  }) {
    final w = size.width;
    final h = size.height;

    final WindowSizeClass windowClass;
    if (w < 600) {
      windowClass = WindowSizeClass.compact;
    } else if (w < 840) {
      windowClass = WindowSizeClass.medium;
    } else if (w < 1200) {
      windowClass = WindowSizeClass.expanded;
    } else {
      windowClass = WindowSizeClass.large;
    }

    final ScreenTier tier;
    if (w < 360) {
      tier = ScreenTier.ultraCompact;
    } else if (w < 384) {
      tier = ScreenTier.compactPhone;
    } else if (w < 412) {
      tier = ScreenTier.standardPhone;
    } else if (w < 600) {
      tier = ScreenTier.largePhone;
    } else if (w < 840) {
      tier = ScreenTier.mediumTablet;
    } else if (w < 1200) {
      tier = ScreenTier.expandedTablet;
    } else {
      tier = ScreenTier.largeTablet;
    }

    return ResponsiveInfo._(
      width: w,
      height: h,
      textScaleFactor: textScaleFactor,
      windowClass: windowClass,
      tier: tier,
    );
  }

  bool get isLandscape => width > height;
  bool get isShortViewport => height < 480;
  bool get isUltraCompact => tier == ScreenTier.ultraCompact;
  bool get isCompact => windowClass == WindowSizeClass.compact;
  bool get isMedium => windowClass == WindowSizeClass.medium;
  bool get isExpanded => windowClass == WindowSizeClass.expanded;
  bool get isLarge => windowClass == WindowSizeClass.large;

  /// Bottom navigation for compact (< 600 dp).
  bool get useBottomNav => width < 600;

  /// Navigation rail for medium & expanded tablets (600–1199 dp).
  bool get useNavigationRail => width >= 600 && width < 1200;

  /// Persistent navigation drawer/sidebar for large workstation tablets (1200+ dp).
  bool get usePersistentDrawer => width >= 1200;

  /// Two-pane Master-Detail split layout for expanded+ tablets (840+ dp)
  /// and medium foldables/tablets in landscape (600+ dp & landscape).
  bool get useMasterDetail => width >= 840 || (width >= 600 && isLandscape);

  /// Minimum interactive target dimension (dp) for touch ergonomics.
  double get minTouchTarget => 44.0;

  /// Responsive horizontal outer margin (dp) per tier.
  double get horizontalPadding {
    switch (tier) {
      case ScreenTier.ultraCompact:
        return 12;
      case ScreenTier.compactPhone:
        return 16;
      case ScreenTier.standardPhone:
      case ScreenTier.largePhone:
        return 20;
      case ScreenTier.mediumTablet:
      case ScreenTier.expandedTablet:
        return 24;
      case ScreenTier.largeTablet:
        return 32;
    }
  }

  /// Responsive gap between cards/grid items (dp).
  double get gridSpacing {
    switch (tier) {
      case ScreenTier.ultraCompact:
        return 10;
      case ScreenTier.compactPhone:
      case ScreenTier.standardPhone:
      case ScreenTier.largePhone:
        return 12;
      case ScreenTier.mediumTablet:
      case ScreenTier.expandedTablet:
      case ScreenTier.largeTablet:
        return 16;
    }
  }

  /// Adaptive product/store card column count for the current container width.
  int gridColumnsForWidth(double availableWidth, {int maxColumns = 4}) {
    if (availableWidth < 340) return 1;
    if (availableWidth < 600) {
      return (isLandscape && availableWidth >= 500) ? math.min(3, maxColumns) : 2;
    }
    if (availableWidth < 840) {
      return isLandscape ? math.min(3, maxColumns) : 2;
    }
    if (availableWidth < 1160) {
      return isLandscape ? math.min(3, maxColumns) : 2;
    }
    return math.min(4, maxColumns);
  }

  int get productGridColumns => gridColumnsForWidth(width);

  /// Bottom scroll padding so floating mobile nav never obscures last items.
  double get bottomContentPadding => useBottomNav ? 104 : 32;

  /// Maximum centered width for main dashboard/browse content on Tier G tablets.
  double get maxContentWidth => isLarge ? 1360 : double.infinity;

  /// Maximum centered width for single-focus forms, auth, and reading screens.
  double get maxFormWidth {
    if (isCompact) return 460;
    if (isMedium) return 520;
    return 560;
  }

  /// Constrained modal/dialog max width on tablets (480–560 dp).
  double get modalMaxWidth => isCompact ? width : 520;

  /// Scale-safe extra vertical allowance for text scaling (1.0x–1.3x+).
  double get textScaleBoost => math.max(1.0, textScaleFactor);
}

/// Centers content on wide tablets while keeping edge-to-edge fluidity on phones.
class ResponsiveContentContainer extends StatelessWidget {
  final Widget child;
  final double? maxWidth;
  final EdgeInsetsGeometry? padding;

  const ResponsiveContentContainer({
    super.key,
    required this.child,
    this.maxWidth,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final info = ResponsiveInfo.of(context);
    final effectiveMaxWidth = maxWidth ?? info.maxContentWidth;
    final content = padding != null
        ? Padding(padding: padding!, child: child)
        : child;

    if (!effectiveMaxWidth.isFinite) {
      return content;
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: effectiveMaxWidth),
        child: content,
      ),
    );
  }
}

/// Navigation destination descriptor shared across Bottom Nav, NavigationRail,
/// and persistent Navigation Drawer.
class AdaptiveNavDestination {
  final AppIconGlyph icon;
  final AppIconGlyph activeIcon;
  final String label;
  final int badgeCount;

  const AdaptiveNavDestination({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount = 0,
  });
}

Widget _buildBadgedNavIcon({
  required Widget icon,
  required int badgeCount,
  required bool isDark,
}) {
  if (badgeCount <= 0) return icon;
  final label = badgeCount > 99 ? '99+' : '$badgeCount';
  return Stack(
    clipBehavior: Clip.none,
    children: [
      icon,
      Positioned(
        top: -5,
        right: -8,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1.5),
          constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
          decoration: BoxDecoration(
            color: AppColors.primaryMaroon,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isDark ? const Color(0xFF1C1A21) : AppColors.pureWhite,
              width: 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.pureWhite,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              height: 1.0,
            ),
          ),
        ),
      ),
    ],
  );
}

/// Adaptive navigation shell that implements Material Design 3 Window Size Classes:
/// - `< 600 dp`: Bottom navigation (floating pill or Material NavigationBar)
/// - `600–1199 dp`: Left `NavigationRail`
/// - `>= 1200 dp`: Left persistent Navigation Drawer sidebar (256 dp)
class ResponsiveAdaptiveScaffold extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<AdaptiveNavDestination> destinations;
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? brandHeader;
  final Widget? topBanner;
  final bool useFloatingPillBottomBar;
  final bool extendBodyOnCompact;

  const ResponsiveAdaptiveScaffold({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
    required this.body,
    this.appBar,
    this.brandHeader,
    this.topBanner,
    this.useFloatingPillBottomBar = false,
    this.extendBodyOnCompact = false,
  });

  @override
  Widget build(BuildContext context) {
    final info = ResponsiveInfo.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? const Color(0xFF18161C) : AppColors.pureWhite;
    final borderColor = isDark ? const Color(0xFF2E2A36) : AppColors.lightGrey;

    final bodyWithBanner = Column(
      children: [
        if (topBanner != null) topBanner!,
        Expanded(child: body),
      ],
    );

    if (info.usePersistentDrawer) {
      return Scaffold(
        appBar: appBar,
        body: SafeArea(
          top: appBar == null,
          child: Row(
            children: [
              _PersistentNavigationSidebar(
                selectedIndex: selectedIndex,
                onDestinationSelected: onDestinationSelected,
                destinations: destinations,
                brandHeader: brandHeader,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
              ),
              Expanded(child: bodyWithBanner),
            ],
          ),
        ),
      );
    }

    if (info.useNavigationRail) {
      final showExtendedRail = info.width >= 960;
      return Scaffold(
        appBar: appBar,
        body: SafeArea(
          top: appBar == null,
          child: Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: surfaceColor,
                  border: Border(
                    right: BorderSide(color: borderColor, width: 1),
                  ),
                ),
                child: NavigationRail(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: onDestinationSelected,
                  extended: showExtendedRail,
                  minWidth: 72,
                  minExtendedWidth: 216,
                  backgroundColor: surfaceColor,
                  indicatorColor: isDark
                      ? const Color(0xFF3A1A24)
                      : AppColors.lightPinkBlush,
                  labelType: showExtendedRail
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  leading: brandHeader != null
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                          child: brandHeader,
                        )
                      : null,
                  selectedIconTheme: IconThemeData(
                    color: isDark
                        ? const Color(0xFFFFB3C1)
                        : AppColors.primaryMaroon,
                  ),
                  selectedLabelTextStyle: TextStyle(
                    color: isDark
                        ? const Color(0xFFFFB3C1)
                        : AppColors.primaryMaroon,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  destinations: destinations
                      .map(
                        (d) => NavigationRailDestination(
                          icon: _buildBadgedNavIcon(
                            icon: AppIcon(d.icon),
                            badgeCount: d.badgeCount,
                            isDark: isDark,
                          ),
                          selectedIcon: _buildBadgedNavIcon(
                            icon: AppIcon(d.activeIcon),
                            badgeCount: d.badgeCount,
                            isDark: isDark,
                          ),
                          label: Text(
                            d.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              Expanded(child: bodyWithBanner),
            ],
          ),
        ),
      );
    }

    // Compact (< 600 dp): Tiers A–D bottom navigation
    return Scaffold(
      appBar: appBar,
      extendBody: extendBodyOnCompact && useFloatingPillBottomBar,
      body: bodyWithBanner,
      bottomNavigationBar: useFloatingPillBottomBar
          ? _CompactPillBottomBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: onDestinationSelected,
              destinations: destinations,
              info: info,
            )
          : NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: onDestinationSelected,
              backgroundColor: surfaceColor,
              height: info.isUltraCompact ? 62 : 70,
              labelBehavior: info.isUltraCompact
                  ? NavigationDestinationLabelBehavior.onlyShowSelected
                  : NavigationDestinationLabelBehavior.alwaysShow,
              indicatorColor: isDark
                  ? const Color(0xFF3A1A24)
                  : AppColors.lightPinkBlush,
              destinations: destinations
                  .map(
                    (d) => NavigationDestination(
                      icon: _buildBadgedNavIcon(
                        icon: AppIcon(d.icon),
                        badgeCount: d.badgeCount,
                        isDark: isDark,
                      ),
                      selectedIcon: _buildBadgedNavIcon(
                        icon: AppIcon(
                          d.activeIcon,
                          color: isDark
                              ? const Color(0xFFFFB3C1)
                              : AppColors.primaryMaroon,
                        ),
                        badgeCount: d.badgeCount,
                        isDark: isDark,
                      ),
                      label: d.label,
                    ),
                  )
                  .toList(),
            ),
    );
  }
}

class _PersistentNavigationSidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<AdaptiveNavDestination> destinations;
  final Widget? brandHeader;
  final Color surfaceColor;
  final Color borderColor;

  const _PersistentNavigationSidebar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
    required this.brandHeader,
    required this.surfaceColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = isDark
        ? const Color(0xFF3A1A24)
        : AppColors.lightPinkBlush.withValues(alpha: 0.7);
    final activeFg =
        isDark ? const Color(0xFFFFB3C1) : AppColors.primaryMaroon;
    final inactiveFg = isDark ? const Color(0xFFA8A2B3) : AppColors.darkNavy;

    return Container(
      width: 256,
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(right: BorderSide(color: borderColor, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (brandHeader != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: brandHeader,
              ),
            ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: destinations.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final item = destinations[index];
                final selected = index == selectedIndex;
                return Material(
                  color: selected ? activeBg : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: () => onDestinationSelected(index),
                    borderRadius: BorderRadius.circular(14),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            AppIcon(
                              selected ? item.activeIcon : item.icon,
                              size: 22,
                              color: selected ? activeFg : inactiveFg,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected ? activeFg : inactiveFg,
                                ),
                              ),
                            ),
                            if (item.badgeCount > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 20,
                                  minHeight: 20,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryMaroon,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  item.badgeCount > 99
                                      ? '99+'
                                      : '${item.badgeCount}',
                                  style: const TextStyle(
                                    color: AppColors.pureWhite,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactPillBottomBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<AdaptiveNavDestination> destinations;
  final ResponsiveInfo info;

  const _CompactPillBottomBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
    required this.info,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isUltra = info.isUltraCompact;
    final bottomMargin = isUltra ? 8.0 : 14.0;
    final hasFiveTabs = destinations.length >= 5;
    final dockMaxWidth = isUltra
        ? (info.width - 16)
        : (hasFiveTabs ? math.min(info.width - 24, 326.0) : 276.0);
    final itemWidth = hasFiveTabs
        ? (isUltra ? 44.0 : 50.0)
        : (isUltra ? 46.0 : 54.0);

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomMargin),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.max(220.0, dockMaxWidth),
              ),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.42 : 0.12,
                      ),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isUltra ? 6 : 8,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1C1A21).withValues(alpha: 0.90)
                            : AppColors.pureWhite.withValues(alpha: 0.90),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.white.withValues(alpha: 0.95),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: List.generate(destinations.length, (index) {
                          final item = destinations[index];
                          final selected = index == selectedIndex;
                          final inactiveColor = isDark
                              ? const Color(0xFFD6D1DF)
                              : AppColors.inkBlack;

                          return Flexible(
                            child: Semantics(
                              button: true,
                              selected: selected,
                              label: item.label,
                              child: Tooltip(
                                message: item.label,
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () => onDestinationSelected(index),
                                    borderRadius: BorderRadius.circular(18),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 220),
                                      curve: Curves.easeOutCubic,
                                      width: itemWidth,
                                      height: isUltra ? 44 : 48,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        gradient: selected
                                            ? LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                colors: isDark
                                                    ? const [
                                                        Color(0xFFC4204A),
                                                        Color(0xFF8F1133),
                                                      ]
                                                    : const [
                                                        Color(0xFF2B2B30),
                                                        Color(0xFF121214),
                                                      ],
                                              )
                                            : null,
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: Center(
                                        child: _buildBadgedNavIcon(
                                          icon: AppIcon(
                                            selected
                                                ? item.activeIcon
                                                : item.icon,
                                            size: 21,
                                            color: selected
                                                ? AppColors.pureWhite
                                                : inactiveColor,
                                          ),
                                          badgeCount: item.badgeCount,
                                          isDark: isDark,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two-pane Master-Detail layout for tablets (`>= 840 dp` or landscape `>= 600 dp`).
/// Renders [master] at 38% width and [detail] at 62% width with a subtle vertical divider.
class ResponsiveMasterDetail extends StatelessWidget {
  final Widget master;
  final Widget? detail;
  final Widget emptyDetailPlaceholder;
  final int masterFlex;
  final int detailFlex;

  const ResponsiveMasterDetail({
    super.key,
    required this.master,
    required this.detail,
    required this.emptyDetailPlaceholder,
    this.masterFlex = 38,
    this.detailFlex = 62,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor =
        isDark ? const Color(0xFF2E2A36) : AppColors.hairlineBorder;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: masterFlex, child: master),
        VerticalDivider(width: 1, thickness: 1, color: dividerColor),
        Expanded(
          flex: detailFlex,
          child: detail ?? emptyDetailPlaceholder,
        ),
      ],
    );
  }
}

/// Empty right-hand pane shown in tablet Master-Detail layouts before selection.
class MasterDetailPlaceholder extends StatelessWidget {
  final AppIconGlyph icon;
  final String title;
  final String subtitle;

  const MasterDetailPlaceholder({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF3A1A24)
                      : AppColors.lightPinkBlush,
                  shape: BoxShape.circle,
                ),
                child: AppIcon(
                  icon,
                  size: 32,
                  color: isDark
                      ? const Color(0xFFFFB3C1)
                      : AppColors.primaryMaroon,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: isDark
                          ? const Color(0xFFA8A2B3)
                          : AppColors.mutedSlate,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows a modal bottom sheet on compact screens or a centered constrained dialog/sheet
/// (max 540 dp wide) on tablets.
Future<T?> showResponsiveModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool useSafeArea = true,
}) {
  final info = ResponsiveInfo.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    constraints: BoxConstraints(maxWidth: info.modalMaxWidth),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: builder,
  );
}
