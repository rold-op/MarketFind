import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../core/theme/app_colors.dart';
import 'app_loader.dart';

/// Custom pull-down-to-refresh container powered by the app's brand [AppLoader].
///
/// Works reliably across Android/Windows/Web (`OverscrollNotification`) and
/// iOS/macOS (`BouncingScrollPhysics` negative pixels), ignores nested
/// horizontal scrollables, and triggers subtle haptic feedback at threshold.
class AppPullToRefresh extends StatefulWidget {
  final Future<void> Function() onRefresh;
  final Widget child;
  final double topOffset;
  final double triggerDistance;

  const AppPullToRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.topOffset = 10.0,
    this.triggerDistance = 64.0,
  });

  @override
  State<AppPullToRefresh> createState() => _AppPullToRefreshState();
}

class _AppPullToRefreshState extends State<AppPullToRefresh> {
  static const double _maxPullExtent = 108.0;

  double _pullExtent = 0.0;
  bool _isDragging = false;
  bool _isRefreshing = false;
  bool _thresholdHapticFired = false;

  Future<void> _triggerRefresh() async {
    if (_isRefreshing) return;
    setState(() {
      _isRefreshing = true;
      _pullExtent = widget.triggerDistance;
    });

    final stopwatch = Stopwatch()..start();
    try {
      await widget.onRefresh();
    } finally {
      // Keep the brand preloader visible briefly so fast refreshes feel smooth
      final elapsedMs = stopwatch.elapsedMilliseconds;
      if (elapsedMs < 380) {
        await Future<void>.delayed(Duration(milliseconds: 380 - elapsedMs));
      }
      if (mounted) {
        setState(() {
          _isRefreshing = false;
          _pullExtent = 0.0;
          _isDragging = false;
          _thresholdHapticFired = false;
        });
      }
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    // Only respond to the primary vertical scrollable
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical) {
      return false;
    }

    if (_isRefreshing) return false;

    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null &&
          notification.metrics.pixels <= 0.5) {
        _isDragging = true;
        _thresholdHapticFired = false;
      } else {
        _isDragging = false;
      }
      return false;
    }

    if (notification is OverscrollNotification) {
      if (_isDragging &&
          notification.dragDetails != null &&
          notification.overscroll < 0) {
        final next =
            (_pullExtent - (notification.overscroll * 0.55)).clamp(
          0.0,
          _maxPullExtent,
        );
        if (next >= widget.triggerDistance && !_thresholdHapticFired) {
          _thresholdHapticFired = true;
          HapticFeedback.lightImpact();
        }
        if (next != _pullExtent) {
          setState(() => _pullExtent = next);
        }
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final pixels = notification.metrics.pixels;
      if (pixels < 0 && notification.dragDetails != null) {
        _isDragging = true;
        final next = (-pixels * 0.85).clamp(0.0, _maxPullExtent);
        if (next >= widget.triggerDistance && !_thresholdHapticFired) {
          _thresholdHapticFired = true;
          HapticFeedback.lightImpact();
        }
        if (next != _pullExtent) {
          setState(() => _pullExtent = next);
        }
      } else if (pixels > 0.5 && _pullExtent > 0) {
        setState(() {
          _pullExtent = 0.0;
          _isDragging = false;
          _thresholdHapticFired = false;
        });
      }
      return false;
    }

    if (notification is ScrollEndNotification) {
      if (_pullExtent >= widget.triggerDistance) {
        _triggerRefresh();
      } else if (_pullExtent > 0 || _isDragging) {
        setState(() {
          _pullExtent = 0.0;
          _isDragging = false;
          _thresholdHapticFired = false;
        });
      }
      return false;
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progress = (_pullExtent / widget.triggerDistance).clamp(0.0, 1.0);
    final isVisible = _isRefreshing || _pullExtent > 2.0;

    final badgeBg = isDark ? const Color(0xFF26232D) : AppColors.pureWhite;
    final loaderColor =
        isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;

    final topPos = widget.topOffset +
        (_isRefreshing ? 12.0 : (progress * 18.0) - 10.0);

    return ScrollConfiguration(
      behavior: _PullRefreshScrollBehavior(),
      child: NotificationListener<ScrollNotification>(
        onNotification: _handleScrollNotification,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            widget.child,
            if (isVisible)
              Positioned(
                top: topPos,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 160),
                      opacity: _isRefreshing ? 1.0 : progress.clamp(0.15, 1.0),
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 160),
                        scale: _isRefreshing
                            ? 1.0
                            : (0.65 + (0.35 * progress)),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: isDark ? 0.28 : 0.08,
                                ),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: AppLoader(
                            size: 28,
                            color: loaderColor,
                            duration: const Duration(milliseconds: 1200),
                          ),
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

class _PullRefreshScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}
