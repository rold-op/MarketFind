import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../routing/route_names.dart';
import '../../widgets/marketfind_logo.dart';
import '../../widgets/app_icon.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _pageIndex = 0;

  static const _slides = [
    (
      icon: AppIconGlyph.search,
      title: 'Find Products Around MSU & Marawi',
      subtitle:
          'Search local stores without walking from shop to shop across campus and nearby barangays.',
    ),
    (
      icon: AppIconGlyph.compareArrows,
      title: 'Compare Real Store Prices',
      subtitle:
          'See transparent prices, distance from your location, and latest merchant stock updates side by side.',
    ),
    (
      icon: AppIconGlyph.shop,
      title: 'Connect With Local Merchants',
      subtitle:
          'Get directions directly to participating Marawi stores or register your business to list products.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final info = ResponsiveInfo.of(context);
    final compactVertical = info.isUltraCompact || info.isShortViewport;
    final horizontalPad = info.horizontalPadding;
    final verticalPad = compactVertical ? 12.0 : 24.0;
    final badgeSize = compactVertical ? 68.0 : 104.0;
    final useWideSlide = info.width >= 720 && info.isLandscape;

    return Scaffold(
      body: SafeArea(
        child: ResponsiveContentContainer(
          maxWidth: info.isCompact ? double.infinity : 760,
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPad,
            vertical: verticalPad,
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: MarketFindLogo(
                      iconSize: info.isUltraCompact ? 22 : 26,
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.go(RouteNames.login),
                    child: const Text('Skip'),
                  ),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _slides.length,
                  onPageChanged: (idx) => setState(() => _pageIndex = idx),
                  itemBuilder: (context, index) {
                    final slide = _slides[index];
                    final heroBadge = Container(
                      width: badgeSize,
                      height: badgeSize,
                      decoration: const BoxDecoration(
                        color: AppColors.lightPinkBlush,
                        shape: BoxShape.circle,
                      ),
                      child: AppIcon(
                        slide.icon,
                        size: compactVertical ? 34 : 48,
                        color: AppColors.primaryMaroon,
                      ),
                    );
                    final copyBlock = ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: useWideSlide
                            ? CrossAxisAlignment.start
                            : CrossAxisAlignment.center,
                        children: [
                          Text(
                            slide.title,
                            textAlign: useWideSlide
                                ? TextAlign.start
                                : TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(
                                  fontSize: compactVertical ? 19 : null,
                                ),
                          ),
                          SizedBox(height: compactVertical ? 8 : 12),
                          Text(
                            slide.subtitle,
                            textAlign: useWideSlide
                                ? TextAlign.start
                                : TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: AppColors.mutedSlate,
                                  height: 1.45,
                                ),
                          ),
                        ],
                      ),
                    );

                    return Center(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          vertical: compactVertical ? 8 : 16,
                        ),
                        child: useWideSlide
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  heroBadge,
                                  const SizedBox(width: 32),
                                  Expanded(child: copyBlock),
                                ],
                              )
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  heroBadge,
                                  SizedBox(height: compactVertical ? 16 : 28),
                                  copyBlock,
                                ],
                              ),
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _slides.length,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _pageIndex == i ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _pageIndex == i
                          ? AppColors.primaryMaroon
                          : AppColors.hairlineBorder,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              SizedBox(height: compactVertical ? 12 : 24),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: ElevatedButton(
                  onPressed: () {
                    if (_pageIndex < _slides.length - 1) {
                      _controller.nextPage(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOut,
                      );
                    } else {
                      context.go(RouteNames.login);
                    }
                  },
                  child: Text(
                    _pageIndex < _slides.length - 1
                        ? 'Continue'
                        : 'Get Started',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
