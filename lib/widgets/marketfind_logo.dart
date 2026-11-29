import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_colors.dart';

class MarketFindLogo extends StatelessWidget {
  final double iconSize;
  final bool lightText;
  final bool showWordmark;

  const MarketFindLogo({
    super.key,
    this.iconSize = 34,
    this.lightText = false,
    this.showWordmark = true,
  });

  @override
  Widget build(BuildContext context) {
    final safeIconSize = iconSize > 0 ? iconSize : 34.0;
    final emblemSize = safeIconSize * 1.15;
    final glassColor = lightText ? AppColors.pureWhite : AppColors.darkNavy;
    final innerCircleColor =
        lightText ? AppColors.darkNavy : AppColors.pureWhite;

    return Semantics(
      label: 'MARKETFind',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: emblemSize,
            height: emblemSize,
            child: CustomPaint(
              painter: _MarketFindEmblemPainter(
                pinColor: AppColors.primaryMaroon,
                bagColor: AppColors.primaryMaroon,
                glassColor: glassColor,
                innerCircleColor: innerCircleColor,
              ),
            ),
          ),
          if (showWordmark) ...[
            const SizedBox(width: 8),
            Flexible(
              child: RichText(
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: safeIconSize * 0.68,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                  children: [
                    TextSpan(
                      text: 'MARKET',
                      style: TextStyle(color: glassColor),
                    ),
                    const TextSpan(
                      text: 'Find',
                      style: TextStyle(color: AppColors.primaryMaroon),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MarketFindEmblemPainter extends CustomPainter {
  final Color pinColor;
  final Color bagColor;
  final Color glassColor;
  final Color innerCircleColor;

  _MarketFindEmblemPainter({
    required this.pinColor,
    required this.bagColor,
    required this.glassColor,
    required this.innerCircleColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.46;
    final cy = h * 0.43;
    final r = w * 0.37;

    // 1. Maroon Location Pin Teardrop
    final pinPaint = Paint()
      ..color = pinColor
      ..style = PaintingStyle.fill;

    final pinPath = Path();
    pinPath.addArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: r),
      math.pi * 0.75,
      math.pi * 1.5,
    );
    pinPath.lineTo(cx, h * 0.94);
    pinPath.close();
    canvas.drawPath(pinPath, pinPaint);

    // 2. Inner Circle
    final innerPaint = Paint()
      ..color = innerCircleColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, cy), r * 0.68, innerPaint);

    // 3. Shopping Bag inside Pin
    final bagPaint = Paint()
      ..color = bagColor
      ..style = PaintingStyle.fill;

    final bagRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, cy + r * 0.06),
        width: r * 0.64,
        height: r * 0.62,
      ),
      Radius.circular(r * 0.1),
    );
    canvas.drawRRect(bagRect, bagPaint);

    // Bag Handle
    final handlePaint = Paint()
      ..color = bagColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.045
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, cy - r * 0.24),
        width: r * 0.30,
        height: r * 0.28,
      ),
      math.pi,
      math.pi,
      false,
      handlePaint,
    );

    // Bag Eyelets
    final dotPaint = Paint()..color = innerCircleColor;
    canvas.drawCircle(
      Offset(cx - r * 0.13, cy - r * 0.11),
      r * 0.04,
      dotPaint,
    );
    canvas.drawCircle(
      Offset(cx + r * 0.13, cy - r * 0.11),
      r * 0.04,
      dotPaint,
    );

    // 4. Magnifying Glass Arc & Handle
    final glassRingPaint = Paint()
      ..color = glassColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.065
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: r * 0.54),
      -math.pi * 0.45,
      math.pi * 1.15,
      false,
      glassRingPaint,
    );

    final handleGripPaint = Paint()
      ..color = glassColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.13
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(cx + r * 0.56, cy + r * 0.56),
      Offset(w * 0.88, h * 0.88),
      handleGripPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _MarketFindEmblemPainter oldDelegate) {
    return oldDelegate.pinColor != pinColor ||
        oldDelegate.bagColor != bagColor ||
        oldDelegate.glassColor != glassColor ||
        oldDelegate.innerCircleColor != innerCircleColor;
  }
}
