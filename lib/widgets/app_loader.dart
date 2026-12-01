import 'package:material_ui/material_ui.dart';

enum AppLoaderStyle { pathTrace, breathe }

class AppLoader extends StatefulWidget {
  final double size;
  final Color color;
  final String? message;
  final bool fullScreenOverlay;
  final AppLoaderStyle style;
  final Duration duration;

  const AppLoader({
    super.key,
    this.size = 64.0,
    this.color = const Color(0xFFA30E32),
    this.message,
    this.fullScreenOverlay = false,
    this.style = AppLoaderStyle.pathTrace,
    this.duration = const Duration(milliseconds: 1800),
  });

  /// Imperative blocking modal loader for async API calls & submissions
  static void show(
    BuildContext context, {
    String? message,
    Color color = const Color(0xFFA30E32),
    AppLoaderStyle style = AppLoaderStyle.pathTrace,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.38),
      builder: (_) => PopScope(
        canPop: false,
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 32),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: AppLoader(
              size: 68,
              color: color,
              message: message,
              style: style,
            ),
          ),
        ),
      ),
    );
  }

  /// Dismisses the blocking modal loader safely
  static void hide(BuildContext context) {
    if (Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  @override
  State<AppLoader> createState() => _AppLoaderState();
}

class _AppLoaderState extends State<AppLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant AppLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              final pulse = (0.5 - (t - 0.5).abs()) * 2.0;
              final scale = widget.style == AppLoaderStyle.breathe
                  ? 0.95 + (0.09 * Curves.easeInOut.transform(pulse))
                  : 1.0;

              return Transform.scale(
                scale: scale,
                child: CustomPaint(
                  size: Size.square(widget.size),
                  painter: _PointedRibbonPainter(
                    progress: t,
                    color: widget.color,
                    style: widget.style,
                  ),
                ),
              );
            },
          ),
        ),
        if (widget.message != null) ...[
          const SizedBox(height: 14),
          Text(
            widget.message!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.82),
                ),
          ),
        ],
      ],
    );

    if (widget.fullScreenOverlay) {
      return ColoredBox(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.86),
        child: Center(child: content),
      );
    }

    return content;
  }
}

class _PointedRibbonPainter extends CustomPainter {
  final double progress;
  final Color color;
  final AppLoaderStyle style;

  _PointedRibbonPainter({
    required this.progress,
    required this.color,
    required this.style,
  });

  Path _buildLogoPath(double w, double h) {
    double x(double v) => (v / 100.0) * w;
    double y(double v) => (v / 100.0) * h;

    final path = Path()
      ..moveTo(x(34.5), y(49.5))
      ..lineTo(x(34.5), y(69.5))
      ..cubicTo(x(34.5), y(75.5), x(22.5), y(75.5), x(22.5), y(69.5))
      ..lineTo(x(24.0), y(36.0))
      ..cubicTo(x(24.3), y(31.0), x(27.5), y(28.5), x(32.5), y(28.5))
      ..lineTo(x(37.5), y(28.5))
      ..arcToPoint(
        Offset(x(62.5), y(28.5)),
        radius: Radius.elliptical(x(12.5), y(11.5)),
        clockwise: true,
      )
      ..lineTo(x(67.5), y(28.5))
      ..cubicTo(x(72.5), y(28.5), x(75.7), y(31.0), x(76.0), y(36.0))
      ..lineTo(x(77.5), y(69.5))
      ..cubicTo(x(77.5), y(75.5), x(65.5), y(75.5), x(65.5), y(69.5))
      ..lineTo(x(65.5), y(49.5))
      ..cubicTo(x(65.5), y(45.5), x(61.5), y(45.0), x(58.5), y(48.0))
      ..lineTo(x(50.0), y(56.5))
      // Pointed bottom teardrop vertex at (50.0, 84.5)
      ..cubicTo(x(42.2), y(64.5), x(42.2), y(76.5), x(50.0), y(84.5))
      ..cubicTo(x(57.8), y(76.5), x(57.8), y(64.5), x(50.0), y(56.5))
      ..lineTo(x(41.5), y(48.0))
      ..cubicTo(x(38.5), y(45.0), x(34.5), y(45.5), x(34.5), y(49.5))
      ..close();

    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildLogoPath(size.width, size.height);
    final strokeWidth = size.width * 0.066;

    // 1. Subtle background brand silhouette
    final basePaint = Paint()
      ..color = color.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.miter
      ..strokeMiterLimit = 3.0;

    canvas.drawPath(path, basePaint);

    if (style == AppLoaderStyle.breathe) {
      final pulse = (0.5 - (progress - 0.5).abs()) * 2.0;
      final breathePaint = Paint()
        ..color = color.withValues(
          alpha: 0.45 + (0.55 * Curves.easeInOut.transform(pulse)),
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.miter
        ..strokeMiterLimit = 3.0;

      canvas.drawPath(path, breathePaint);
      return;
    }

    // 2. Active traveling stroke along the continuous pointed-teardrop path
    final activePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.miter
      ..strokeMiterLimit = 3.0;

    for (final metric in path.computeMetrics()) {
      final length = metric.length;
      final eased = Curves.easeInOutCubic.transform(progress);
      final segmentLength = length * 0.42;
      final start = (eased * length) % length;
      final end = start + segmentLength;

      if (end <= length) {
        canvas.drawPath(metric.extractPath(start, end), activePaint);
      } else {
        canvas.drawPath(metric.extractPath(start, length), activePaint);
        canvas.drawPath(metric.extractPath(0, end - length), activePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PointedRibbonPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.style != style;
}
