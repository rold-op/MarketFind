import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _totalDuration = Duration(milliseconds: 5000);

  // Exact MARKETFinder color branding tokens
  static const Color _primaryMaroon = Color(0xFFA4133C);
  static const Color _darkNavy = Color(0xFF1E2A3A);
  static const Color _pureWhite = Color(0xFFFFFFFF);
  static const Color _mutedSlate = Color(0xFF5A6577);

  late final AnimationController _controller;

  // 1. 0.00s – 0.50s (Pin-Tip Origin dot scale-in), 0.65s – 0.95s (fade-out)
  late final Animation<double> _originScale;
  late final Animation<double> _originFadeOut;

  // 2. 0.38s – 2.80s (Continuous symmetric stroke fill), 0.45s – 1.15s (pin tip fill)
  late final Animation<double> _strokeProgress;
  late final Animation<double> _pinFillOpacity;

  // 3. 2.80s – 4.10s (Center group lift + MARKETFinder spring pop-up)
  late final Animation<double> _groupLiftY;
  late final Animation<double> _brandScale;
  late final Animation<double> _brandOffsetY;
  late final Animation<double> _brandOpacity;

  // 4. 3.95s – 5.00s (Bottom tagline slide-up & hold)
  late final Animation<double> _taglineOpacity;
  late final Animation<double> _taglineOffsetY;

  // Pre-built exact SVG paths (viewBox="36 32 128 138")
  late final Path _pinTipFillPath;
  late final Path _rightStrokePath;
  late final Path _leftStrokePath;

  bool _navigated = false;

  @override
  void initState() {
    super.initState();

    _pinTipFillPath = _buildPinTipFillPath();
    _rightStrokePath = _buildRightStrokePath();
    _leftStrokePath = _buildLeftStrokePath();

    _controller = AnimationController(
      vsync: this,
      duration: _totalDuration,
    );

    // Phase 1: 0.00s–0.50s scale in, 0.65s–0.95s fade out
    _originScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.00, 0.10, curve: Curves.easeOutBack),
      ),
    );
    _originFadeOut = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.13, 0.19, curve: Curves.easeOut),
      ),
    );

    // Phase 2: 0.38s–2.80s continuous stroke draw, 0.45s–1.15s solid pin tip fill
    _strokeProgress = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.076, 0.56, curve: Curves.easeInOutCubic),
      ),
    );
    _pinFillOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.09, 0.23, curve: Curves.easeInOut),
      ),
    );

    // Phase 3: 2.80s–4.10s group lift & MARKETFinder spring pop-up
    _groupLiftY = Tween<double>(begin: 0.0, end: -8.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.56, 0.82, curve: Curves.easeOutCubic),
      ),
    );
    _brandScale = Tween<double>(begin: 0.84, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.56, 0.82, curve: Curves.easeOutBack),
      ),
    );
    _brandOffsetY = Tween<double>(begin: 14.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.56, 0.82, curve: Curves.easeOutBack),
      ),
    );
    _brandOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.56, 0.72, curve: Curves.easeOut),
      ),
    );

    // Phase 4: 3.95s–5.00s bottom tagline slide-up & hold
    _taglineOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.79, 0.93, curve: Curves.easeOutCubic),
      ),
    );
    _taglineOffsetY = Tween<double>(begin: 8.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.79, 0.93, curve: Curves.easeOutCubic),
      ),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _navigateAfterSplash();
      }
    });

    _controller.forward();
  }

  static Path _buildPinTipFillPath() {
    // M 100 156 C 95 148, 91 141, 90 135 Q 100 143, 110 135 C 109 141, 105 148, 100 156 Z
    return Path()
      ..moveTo(100, 156)
      ..cubicTo(95, 148, 91, 141, 90, 135)
      ..quadraticBezierTo(100, 143, 110, 135)
      ..cubicTo(109, 141, 105, 148, 100, 156)
      ..close();
  }

  static Path _buildRightStrokePath() {
    // M 100 155 C 93 145, 89 136, 89 128 C 89 120, 95 115, 100 111
    // L 118 93 Q 122 89, 124 96 L 130 139 Q 131 143, 136 143
    // L 142 143 Q 147 143, 146 138 L 139 74 Q 138 68, 131 68
    // L 122 68 Q 118 68, 118 62 C 118 51, 110 43, 100 43
    return Path()
      ..moveTo(100, 155)
      ..cubicTo(93, 145, 89, 136, 89, 128)
      ..cubicTo(89, 120, 95, 115, 100, 111)
      ..lineTo(118, 93)
      ..quadraticBezierTo(122, 89, 124, 96)
      ..lineTo(130, 139)
      ..quadraticBezierTo(131, 143, 136, 143)
      ..lineTo(142, 143)
      ..quadraticBezierTo(147, 143, 146, 138)
      ..lineTo(139, 74)
      ..quadraticBezierTo(138, 68, 131, 68)
      ..lineTo(122, 68)
      ..quadraticBezierTo(118, 68, 118, 62)
      ..cubicTo(118, 51, 110, 43, 100, 43);
  }

  static Path _buildLeftStrokePath() {
    // M 100 155 C 107 145, 111 136, 111 128 C 111 120, 105 115, 100 111
    // L 82 93 Q 78 89, 76 96 L 70 139 Q 69 143, 64 143
    // L 58 143 Q 53 143, 54 138 L 61 74 Q 62 68, 69 68
    // L 78 68 Q 82 68, 82 62 C 82 51, 90 43, 100 43
    return Path()
      ..moveTo(100, 155)
      ..cubicTo(107, 145, 111, 136, 111, 128)
      ..cubicTo(111, 120, 105, 115, 100, 111)
      ..lineTo(82, 93)
      ..quadraticBezierTo(78, 89, 76, 96)
      ..lineTo(70, 139)
      ..quadraticBezierTo(69, 143, 64, 143)
      ..lineTo(58, 143)
      ..quadraticBezierTo(53, 143, 54, 138)
      ..lineTo(61, 74)
      ..quadraticBezierTo(62, 68, 69, 68)
      ..lineTo(78, 68)
      ..quadraticBezierTo(82, 68, 82, 62)
      ..cubicTo(82, 51, 90, 43, 100, 43);
  }

  Future<void> _navigateAfterSplash() async {
    if (_navigated || !mounted) return;
    _navigated = true;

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
      } else {
        context.go('/shopper/home');
      }
    } catch (_) {
      if (mounted) context.go('/login');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: _pureWhite,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isShort = constraints.maxHeight < 420;
            final iconWidth = math.min(
              constraints.maxWidth * 0.36,
              isShort ? 92.0 : 128.0,
            );
            final iconHeight = iconWidth * (138.0 / 128.0);
            final wordmarkFontSize = isShort ? 26.0 : 32.0;

            return AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final originScale =
                    reduceMotion ? 0.0 : _originScale.value.clamp(0.0, 1.3);
                final originOpacity =
                    reduceMotion ? 0.0 : _originFadeOut.value.clamp(0.0, 1.0);
                final strokeProgress =
                    reduceMotion ? 1.0 : _strokeProgress.value.clamp(0.0, 1.0);
                final pinFillOpacity =
                    reduceMotion ? 1.0 : _pinFillOpacity.value.clamp(0.0, 1.0);

                final groupLiftY = reduceMotion ? -8.0 : _groupLiftY.value;
                final brandScale = reduceMotion ? 1.0 : _brandScale.value;
                final brandOffsetY = reduceMotion ? 0.0 : _brandOffsetY.value;
                final brandOpacity =
                    reduceMotion ? 1.0 : _brandOpacity.value.clamp(0.0, 1.0);

                final taglineOpacity =
                    reduceMotion ? 1.0 : _taglineOpacity.value.clamp(0.0, 1.0);
                final taglineOffsetY =
                    reduceMotion ? 0.0 : _taglineOffsetY.value;

                return SizedBox.expand(
                  child: Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: Transform.translate(
                            offset: Offset(0, groupLiftY),
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: iconWidth,
                                    height: iconHeight,
                                    child: CustomPaint(
                                      painter: _MarketFinderEmblemPainter(
                                        pinTipFillPath: _pinTipFillPath,
                                        rightStrokePath: _rightStrokePath,
                                        leftStrokePath: _leftStrokePath,
                                        primaryMaroon: _primaryMaroon,
                                        originScale: originScale,
                                        originOpacity: originOpacity,
                                        strokeProgress: strokeProgress,
                                        pinFillOpacity: pinFillOpacity,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: isShort ? 10 : 16),
                                  Opacity(
                                    opacity: brandOpacity,
                                    child: Transform.translate(
                                      offset: Offset(0, brandOffsetY),
                                      child: Transform.scale(
                                        scale: brandScale,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: RichText(
                                            maxLines: 1,
                                            text: TextSpan(
                                              style: TextStyle(
                                                fontFamily: AppTheme.fontFamily,
                                                fontSize: wordmarkFontSize,
                                                letterSpacing:
                                                    wordmarkFontSize * -0.03,
                                                height: 1.1,
                                              ),
                                              children: const [
                                                TextSpan(
                                                  text: 'MARKET',
                                                  style: TextStyle(
                                                    fontFamily:
                                                        AppTheme.fontFamily,
                                                    color: _darkNavy,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text: 'Find',
                                                  style: TextStyle(
                                                    fontFamily:
                                                        AppTheme.fontFamily,
                                                    color: _primaryMaroon,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          0,
                          24,
                          isShort ? 14 : 28,
                        ),
                        child: Opacity(
                          opacity: taglineOpacity,
                          child: Transform.translate(
                            offset: Offset(0, taglineOffsetY),
                            child: Text(
                              'Find stores. Connect directly.',
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: _mutedSlate,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _MarketFinderEmblemPainter extends CustomPainter {
  static const double _vbX = 36.0;
  static const double _vbY = 32.0;
  static const double _vbW = 128.0;
  static const double _vbH = 138.0;

  final Path pinTipFillPath;
  final Path rightStrokePath;
  final Path leftStrokePath;
  final Color primaryMaroon;
  final double originScale;
  final double originOpacity;
  final double strokeProgress;
  final double pinFillOpacity;

  const _MarketFinderEmblemPainter({
    required this.pinTipFillPath,
    required this.rightStrokePath,
    required this.leftStrokePath,
    required this.primaryMaroon,
    required this.originScale,
    required this.originOpacity,
    required this.strokeProgress,
    required this.pinFillOpacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / _vbW, size.height / _vbH);
    final dx = (size.width - (_vbW * scale)) / 2.0;
    final dy = (size.height - (_vbH * scale)) / 2.0;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale, scale);
    canvas.translate(-_vbX, -_vbY);

    // 1. Solid bottom pin tip fill (0.45s – 1.15s)
    if (pinFillOpacity > 0.0) {
      final fillPaint = Paint()
        ..color = primaryMaroon.withValues(alpha: pinFillOpacity)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;
      canvas.drawPath(pinTipFillPath, fillPaint);
    }

    // 2. Continuous symmetric vector strokes (0.38s – 2.80s)
    if (strokeProgress > 0.0) {
      final strokePaint = Paint()
        ..color = primaryMaroon
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;

      _drawPartialPath(canvas, rightStrokePath, strokeProgress, strokePaint);
      _drawPartialPath(canvas, leftStrokePath, strokeProgress, strokePaint);
    }

    // 3. Pin-tip origin dot (cx="100" cy="155" r="3.5")
    if (originOpacity > 0.0 && originScale > 0.0) {
      final dotPaint = Paint()
        ..color = primaryMaroon.withValues(alpha: originOpacity)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;
      canvas.drawCircle(
        const Offset(100, 155),
        3.5 * originScale,
        dotPaint,
      );
    }

    canvas.restore();
  }

  void _drawPartialPath(
    Canvas canvas,
    Path path,
    double progress,
    Paint paint,
  ) {
    if (progress >= 1.0) {
      canvas.drawPath(path, paint);
      return;
    }
    for (final metric in path.computeMetrics()) {
      final drawLen = metric.length * progress;
      if (drawLen > 0.0) {
        canvas.drawPath(metric.extractPath(0.0, drawLen), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MarketFinderEmblemPainter oldDelegate) {
    return oldDelegate.originScale != originScale ||
        oldDelegate.originOpacity != originOpacity ||
        oldDelegate.strokeProgress != strokeProgress ||
        oldDelegate.pinFillOpacity != pinFillOpacity ||
        oldDelegate.primaryMaroon != primaryMaroon;
  }
}
