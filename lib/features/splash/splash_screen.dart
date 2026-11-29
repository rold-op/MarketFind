import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/app_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _storyController;
  late final AnimationController _settleRadarController;

  // Phase 1 (0.00 - 0.47 / ~3.4s): Standing character turns head side-to-side; lens tracks active eye
  // Phase 2 (0.47 - 0.80 / ~2.4s): Character runs across to the right
  // Phase 3 (0.72 - 0.96 / ~1.7s): MARKETFind logo falls & bounces into place
  late final Animation<double> _headTurn;
  late final Animation<double> _runProgress;
  late final Animation<double> _characterOpacity;
  late final Animation<double> _logoDropY;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;

  @override
  void initState() {
    super.initState();

    _storyController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 7200),
    );

    _settleRadarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _headTurn = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: -1.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 38,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: -1.0)
            .chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 37,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -1.0, end: 0.25)
            .chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 25,
      ),
    ]).animate(
      CurvedAnimation(
        parent: _storyController,
        curve: const Interval(0.0, 0.47),
      ),
    );

    _runProgress = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _storyController,
        curve: const Interval(0.47, 0.80, curve: Curves.easeInOutCubic),
      ),
    );

    _characterOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _storyController,
        curve: const Interval(0.73, 0.82, curve: Curves.easeOut),
      ),
    );

    _logoDropY = Tween<double>(begin: -210, end: 0).animate(
      CurvedAnimation(
        parent: _storyController,
        curve: const Interval(0.72, 0.95, curve: Curves.bounceOut),
      ),
    );

    _logoScale = Tween<double>(begin: 0.84, end: 1.0).animate(
      CurvedAnimation(
        parent: _storyController,
        curve: const Interval(0.72, 0.90, curve: Curves.easeOutBack),
      ),
    );

    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _storyController,
        curve: const Interval(0.70, 0.80, curve: Curves.easeIn),
      ),
    );

    _storyController.forward().whenComplete(() {
      if (mounted) {
        _settleRadarController.repeat();
      }
    });

    _navigateAfterSplash();
  }

  Future<void> _navigateAfterSplash() async {
    await Future.delayed(const Duration(milliseconds: 7800));
    if (!mounted) return;

    try {
      final client = ref.read(supabaseClientProvider);
      final session = client.auth.currentSession;

      if (session == null) {
        if (mounted) context.go('/login');
        return;
      }

      final user = session.user;
      String role =
          (user.userMetadata?['role'] as String?)?.toLowerCase() ?? '';

      if (role.isEmpty) {
        final profile = await client
            .from('profiles')
            .select('role')
            .eq('id', user.id)
            .maybeSingle();
        role = (profile?['role'] as String?)?.toLowerCase() ?? 'shopper';
      }

      if (!mounted) return;
      if (role == 'merchant') {
        context.go('/merchant/dashboard');
      } else if (role == 'admin') {
        context.go('/admin/dashboard');
      } else {
        context.go('/shopper/home');
      }
    } catch (_) {
      if (mounted) context.go('/login');
    }
  }

  @override
  void dispose() {
    _storyController.dispose();
    _settleRadarController.dispose();
    super.dispose();
  }

  Widget _buildSubtlePulse() {
    return AnimatedBuilder(
      animation: _settleRadarController,
      builder: (_, __) {
        if (!_settleRadarController.isAnimating) {
          return const SizedBox.shrink();
        }
        final p = _settleRadarController.value;
        final size = 82 + (p * 84);
        final opacity = (1.0 - p).clamp(0.0, 1.0) * 0.24;
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.primaryMaroon.withValues(alpha: opacity),
              width: 2.2,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF111014) : const Color(0xFFF7F7F9);
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.darkNavy;

    return Scaffold(
      backgroundColor: bgColor,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = math.min(constraints.maxWidth, 440.0);

          return Center(
            child: SizedBox(
              width: maxWidth,
              height: 360,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Final MARKETFind Logo that falls & bounces in
                  AnimatedBuilder(
                    animation: _storyController,
                    builder: (_, child) {
                      return Opacity(
                        opacity: _logoOpacity.value,
                        child: Transform.translate(
                          offset: Offset(0, _logoDropY.value),
                          child: Transform.scale(
                            scale: _logoScale.value,
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 164,
                          height: 164,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              _buildSubtlePulse(),
                              Container(
                                width: 82,
                                height: 82,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryMaroon,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.primaryMaroon.withValues(
                                        alpha: isDark ? 0.45 : 0.28,
                                      ),
                                      blurRadius: 24,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.location_on_rounded,
                                  size: 42,
                                  color: AppColors.pureWhite,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'MARKET',
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                                color: primaryText,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const Text(
                              'Find',
                              style: TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryMaroon,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Standing Explorer Character (Magnifying glass tracks active eye -> Runs -> Drops Logo)
                  AnimatedBuilder(
                    animation: _storyController,
                    builder: (_, __) {
                      final t = _storyController.value;
                      final isRunning = t >= 0.47;

                      const standX = 0.0;
                      final runX = _runProgress.value * (maxWidth * 0.95);
                      final posX = isRunning ? runX : standX;

                      final stridePhase =
                          isRunning ? _runProgress.value * math.pi * 14 : 0.0;

                      final bobY =
                          isRunning ? -(math.sin(stridePhase).abs()) * 14 : 0.0;

                      final tilt = isRunning ? 0.12 : 0.0;

                      return Opacity(
                        opacity: _characterOpacity.value,
                        child: Transform.translate(
                          offset: Offset(posX, bobY + 12),
                          child: Transform.rotate(
                            angle: tilt,
                            child: SizedBox(
                              width: 264,
                              height: 208,
                              child: CustomPaint(
                                painter: _ExplorerPainter(
                                  isRunning: isRunning,
                                  headTurn: isRunning ? 0.65 : _headTurn.value,
                                  stridePhase: stridePhase,
                                  isDark: isDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ExplorerPainter extends CustomPainter {
  final bool isRunning;
  final double headTurn;
  final double stridePhase;
  final bool isDark;

  _ExplorerPainter({
    required this.isRunning,
    required this.headTurn,
    required this.stridePhase,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.46;
    final cy = size.height * 0.56;

    const maroon = AppColors.primaryMaroon;
    const navy = Color(0xFF1F2437);
    const skin = Color(0xFFF3C6A5);
    const outline = Color(0xFF1A1822);

    final legSwing = isRunning ? math.sin(stridePhase) * 0.78 : 0.0;

    // Ground shadow
    final shadowScale =
        isRunning ? (1.0 - (math.sin(stridePhase).abs() * 0.22)) : 1.0;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, size.height - 14),
        width: 82 * shadowScale,
        height: 13 * shadowScale,
      ),
      Paint()..color = Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
    );

    // Dust puffs when running
    if (isRunning) {
      final puffPaint = Paint()..color = maroon.withValues(alpha: 0.24);
      canvas.drawCircle(Offset(cx - 42, size.height - 22), 10, puffPaint);
      canvas.drawCircle(Offset(cx - 62, size.height - 30), 6.5, puffPaint);
    }

    // Back leg
    _drawLimb(
      canvas,
      start: Offset(cx - 7, cy + 20),
      angle: -legSwing,
      length: 30,
      thickness: 11.5,
      color: navy,
      shoeColor: maroon,
      hasShoe: true,
    );

    // Front leg
    _drawLimb(
      canvas,
      start: Offset(cx + 7, cy + 20),
      angle: legSwing,
      length: 30,
      thickness: 11.5,
      color: navy,
      shoeColor: maroon,
      hasShoe: true,
    );

    // Hoodie torso
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy + 3), width: 44, height: 44),
      const Radius.circular(18),
    );
    canvas.drawRRect(torsoRect, Paint()..color = maroon);
    canvas.drawRRect(
      torsoRect,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8,
    );

    // Backpack
    final packRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx - 24, cy + 2), width: 17, height: 30),
      const Radius.circular(8),
    );
    canvas.drawRRect(packRect, Paint()..color = navy);

    // Back arm
    _drawLimb(
      canvas,
      start: Offset(cx - 14, cy - 8),
      angle: isRunning ? -legSwing * 0.8 : 0.22,
      length: 23,
      thickness: 9.5,
      color: maroon,
      shoeColor: skin,
      hasShoe: true,
    );

    // Head turning side-to-side around neck pivot
    final neckPivot = Offset(cx, cy - 17);
    final headCenter = Offset(neckPivot.dx + (headTurn * 9.0), cy - 34);
    final headScaleX = (1.0 - (headTurn.abs() * 0.14)).clamp(0.82, 1.0);

    canvas.save();
    canvas.translate(headCenter.dx, headCenter.dy);
    canvas.scale(headScaleX, 1.0);

    canvas.drawCircle(Offset.zero, 25, Paint()..color = skin);
    canvas.drawCircle(
      Offset.zero,
      25,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8,
    );

    // Cap dome
    final capRect = Rect.fromCircle(center: Offset.zero, radius: 25.8);
    canvas.drawArc(
      capRect,
      math.pi * 0.95,
      math.pi * 1.15,
      true,
      Paint()..color = navy,
    );

    // Cap visor shifting with head turn
    final visorDir = headTurn >= 0 ? 1.0 : -1.0;
    canvas.drawLine(
      Offset(visorDir * 6, -13),
      Offset(visorDir * 35, -8),
      Paint()
        ..color = maroon
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );

    // Eyes looking side-to-side
    final lookX = headTurn * 7.5;
    for (final dx in [-7.5, 7.5]) {
      canvas.drawCircle(
        Offset(dx + lookX, 2),
        3.6,
        Paint()..color = outline,
      );
    }

    // Active eye position that the magnifying glass tracks directly
    final activeEyeOffset = Offset(
      (headTurn >= 0 ? 7.5 : -7.5) + lookX,
      2,
    );

    canvas.restore();

    // Exact canvas position of the eye being peered through
    final trackedEyeCenter = Offset(
      headCenter.dx + (activeEyeOffset.dx * headScaleX),
      headCenter.dy + activeEyeOffset.dy,
    );

    // Lens held right over the eye, tracking left/right as the head turns
    final lensCenter = Offset(
      trackedEyeCenter.dx + (headTurn * 4.0),
      trackedEyeCenter.dy - 1.0,
    );

    // Hand reaching up to hold the magnifying glass near the eye
    final handPos = Offset(
      lensCenter.dx + (headTurn >= 0 ? 11.0 : -11.0),
      lensCenter.dy + 19.0,
    );

    canvas.drawLine(
      Offset(cx + 12, cy - 7),
      handPos,
      Paint()
        ..color = maroon
        ..strokeWidth = 9.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(handPos, 6.5, Paint()..color = skin);

    // Magnifying glass handle connected to hand
    canvas.drawLine(
      handPos,
      Offset(
        lensCenter.dx + (headTurn >= 0 ? 7.0 : -7.0),
        lensCenter.dy + 13.0,
      ),
      Paint()
        ..color = navy
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round,
    );

    // Lens glass over the eye
    canvas.drawCircle(
      lensCenter,
      16.5,
      Paint()..color = const Color(0xFFD9F2FF).withValues(alpha: 0.45),
    );
    canvas.drawCircle(
      lensCenter,
      16.5,
      Paint()
        ..color = maroon
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0,
    );

    // Subtle glass highlight arc
    canvas.drawArc(
      Rect.fromCircle(center: lensCenter, radius: 10.5),
      -math.pi * 0.78,
      math.pi * 0.42,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawLimb(
    Canvas canvas, {
    required Offset start,
    required double angle,
    required double length,
    required double thickness,
    required Color color,
    required Color shoeColor,
    required bool hasShoe,
  }) {
    final end = Offset(
      start.dx + math.sin(angle) * length,
      start.dy + math.cos(angle) * length,
    );
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = color
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round,
    );
    if (hasShoe) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(end.dx + 4.5, end.dy + 3),
          width: 18,
          height: 9.5,
        ),
        Paint()..color = shoeColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ExplorerPainter oldDelegate) {
    return oldDelegate.isRunning != isRunning ||
        oldDelegate.headTurn != headTurn ||
        oldDelegate.stridePhase != stridePhase ||
        oldDelegate.isDark != isDark;
  }
}
