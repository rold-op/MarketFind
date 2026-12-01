import 'package:material_ui/material_ui.dart';
import '../core/theme/app_colors.dart';
import '../models/app_enums.dart';
import 'app_icon.dart';

class AvailabilityBadge extends StatelessWidget {
  final AvailabilityStatus status;
  final int? stockQuantity;
  final bool isStale;

  const AvailabilityBadge({
    super.key,
    required this.status,
    this.stockQuantity,
    this.isStale = false,
  });

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, AppIconGlyph icon) = switch (status) {
      AvailabilityStatus.inStock => (
          AppColors.inStockGreen,
          AppColors.inStockBg,
          AppIconGlyph.checkCircle,
        ),
      AvailabilityStatus.lowStock => (
          AppColors.lowStockAmber,
          AppColors.lowStockBg,
          AppIconGlyph.warning,
        ),
      AvailabilityStatus.outOfStock => (
          AppColors.outOfStockRed,
          AppColors.outOfStockBg,
          AppIconGlyph.cancelCircle,
        ),
      _ => (
          AppColors.unverifiedSlate,
          AppColors.unverifiedBg,
          AppIconGlyph.helpCircle,
        ),
    };

    final showQuantity = stockQuantity != null &&
        stockQuantity! > 0 &&
        (status == AvailabilityStatus.inStock ||
            status == AvailabilityStatus.lowStock);
    final qtyLabel = showQuantity ? ' ($stockQuantity left)' : '';
    final primaryText = '${status.label}$qtyLabel';

    return Semantics(
      label: isStale ? '$primaryText, 7d+ Outdated Info' : primaryText,
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(icon, size: 14, color: fg),
                const SizedBox(width: 4),
                Text(
                  primaryText,
                  softWrap: true,
                  style: TextStyle(
                    color: fg,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (isStale)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.lowStockBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.lowStockAmber.withValues(alpha: 0.4),
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(
                    AppIconGlyph.history,
                    size: 13,
                    color: AppColors.lowStockAmber,
                  ),
                  SizedBox(width: 4),
                  Text(
                    '7d+ Outdated Info',
                    softWrap: true,
                    style: TextStyle(
                      color: AppColors.lowStockAmber,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
