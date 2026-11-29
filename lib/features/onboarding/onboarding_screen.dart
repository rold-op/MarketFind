import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../routing/route_names.dart';
import '../../widgets/marketfind_logo.dart';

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
      icon: Icons.search_rounded,
      title: 'Find Products Around MSU & Marawi',
      subtitle:
          'Search local stores without walking from shop to shop across campus and nearby barangays.',
    ),
    (
      icon: Icons.compare_arrows_rounded,
      title: 'Compare Real Store Prices',
      subtitle:
          'See transparent prices, distance from your location, and latest merchant stock updates side by side.',
    ),
    (
      icon: Icons.store_mall_directory_rounded,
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
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const MarketFindLogo(iconSize: 26),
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
                    return Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 108,
                              height: 108,
                              decoration: const BoxDecoration(
                                color: AppColors.lightPinkBlush,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                slide.icon,
                                size: 52,
                                color: AppColors.primaryMaroon,
                              ),
                            ),
                            const SizedBox(height: 32),
                            Text(
                              slide.title,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              slide.subtitle,
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: AppColors.mutedSlate,
                                    height: 1.5,
                                  ),
                            ),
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
              const SizedBox(height: 24),
              ElevatedButton(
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
                  _pageIndex < _slides.length - 1 ? 'Continue' : 'Get Started',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
