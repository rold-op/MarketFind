import 'package:material_ui/material_ui.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';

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
    final emblemSize = safeIconSize * 1.12;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final wordmarkPrimaryColor = lightText
        ? AppColors.pureWhite
        : (isDark ? const Color(0xFFF4F1F6) : AppColors.darkNavy);

    return Semantics(
      label: 'MARKETFind',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/app_logo.png',
            width: emblemSize,
            height: emblemSize,
            fit: BoxFit.contain,
            color: lightText ? AppColors.pureWhite : null,
            colorBlendMode: lightText ? BlendMode.srcIn : null,
          ),
          if (showWordmark) ...[
            const SizedBox(width: 8),
            Flexible(
              child: RichText(
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: safeIconSize * 0.68,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                  children: [
                    TextSpan(
                      text: 'MARKET',
                      style: TextStyle(color: wordmarkPrimaryColor),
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
