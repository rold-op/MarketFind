import 'package:material_ui/material_ui.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../models/discovery_product_card_model.dart';
import '../util/formatters.dart';
import 'app_icon.dart';
import 'product_image_view.dart';

/// Soft rounded-square icon button inspired by the reference header & hero actions.
class EditorialSquircleButton extends StatelessWidget {
  final AppIconGlyph icon;
  final VoidCallback? onTap;
  final Color? iconColor;
  final Color? backgroundColor;
  final int badgeCount;
  final String? tooltip;
  final double size;
  final bool elevated;

  const EditorialSquircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.iconColor,
    this.backgroundColor,
    this.badgeCount = 0,
    this.tooltip,
    this.size = 44,
    this.elevated = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = backgroundColor ??
        (isDark ? const Color(0xFF26232D) : AppColors.softSurface);
    final fg = iconColor ??
        (isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack);

    final button = Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      elevation: elevated ? 2 : 0,
      shadowColor: Colors.black.withValues(alpha: 0.14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              AppIcon(icon, size: 20, color: fg),
              if (badgeCount > 0)
                Positioned(
                  top: -3,
                  right: -3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryMaroon,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF111014)
                            : AppColors.pureWhite,
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        badgeCount > 99 ? '99+' : '$badgeCount',
                        style: const TextStyle(
                          color: AppColors.pureWhite,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

/// Two-option pill segmented control (e.g. All Items / In Stock Now).
class EditorialSegmentedToggle extends StatelessWidget {
  final String leftLabel;
  final String rightLabel;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const EditorialSegmentedToggle({
    super.key,
    required this.leftLabel,
    required this.rightLabel,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg =
        isDark ? AppColors.primaryMaroon : AppColors.inkBlack;
    final inactiveBg =
        isDark ? const Color(0xFF26232D) : AppColors.softSurface;
    final inactiveFg =
        isDark ? const Color(0xFFD6D1DF) : AppColors.inkBlack;

    Widget buildPill(String label, int idx) {
      final selected = selectedIndex == idx;
      return Expanded(
        child: Material(
          color: selected ? activeBg : inactiveBg,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: () => onChanged(idx),
            borderRadius: BorderRadius.circular(14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? AppColors.pureWhite : inactiveFg,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        buildPill(leftLabel, 0),
        const SizedBox(width: 10),
        buildPill(rightLabel, 1),
      ],
    );
  }
}

/// Editorial boutique product card modeled on the reference grid:
/// Seamless soft-stone surface, full-bleed upper image, floating white heart
/// button, floating white pill tag, concise name, and bold tabular price.
class EditorialProductCard extends StatelessWidget {
  final DiscoveryProductCardModel item;
  final bool isSaved;
  final bool isSelected;
  final VoidCallback onToggleSave;
  final VoidCallback onTap;

  const EditorialProductCard({
    super.key,
    required this.item,
    required this.isSaved,
    this.isSelected = false,
    required this.onToggleSave,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor =
        isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;

    final priceLabel = item.lowestPrice != null
        ? Formatters.formatPhp(item.lowestPrice!)
        : 'Check stores';
    final badgeText = item.storeCount >= 3
        ? '${item.storeCount} Stores'
        : (item.brand.trim().isNotEmpty ? item.brand.trim() : 'Local Deal');

    return Material(
      color: surfaceColor,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: isSelected
                ? Border.all(color: AppColors.primaryMaroon, width: 2)
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Upper full-bleed media with floating white heart & pill badge
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 4 / 3,
                    child: ProductImageView(
                      imageUrl: item.imageUrl,
                      productName: item.name,
                      categoryName: item.categoryName,
                      width: double.infinity,
                      height: double.infinity,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(20),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: onToggleSave,
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: AppColors.pureWhite
                                    .withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(11),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: AppIcon(
                                isSaved
                                    ? AppIconGlyph.heartSolid
                                    : AppIconGlyph.heart,
                                size: 17,
                                color: isSaved
                                    ? AppColors.primaryMaroon
                                    : AppColors.inkBlack,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    bottom: 8,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 120),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.pureWhite.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          badgeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.inkBlack,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: subtleText,
                              height: 1.25,
                            ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              priceLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.tabularPriceStyle.copyWith(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: primaryText,
                              ),
                            ),
                          ),
                          if (item.storeCount > 0) ...[
                            const SizedBox(width: 4),
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: AppColors.primaryMaroon,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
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
