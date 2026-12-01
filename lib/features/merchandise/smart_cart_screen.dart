import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/merchandise_models.dart';
import '../../providers/merchandise_providers.dart';
import '../../util/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_loader.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/app_snack_bar.dart';

class SmartCartScreen extends ConsumerWidget {
  const SmartCartScreen({super.key});

  Future<void> _handleCheckout(BuildContext context, WidgetRef ref) async {
    final receipt = await ref.read(merchandiseProvider.notifier).checkoutCart();
    if (receipt == null || !context.mounted) return;

    AppSnackBar.success(
      context,
      receipt.syncedImmediately
          ? 'Order ${receipt.orderId} completed & synced!'
          : 'Order ${receipt.orderId} saved offline (queued for sync).',
    );

    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primaryText =
            isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
        final subtleText =
            isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.lightGrey,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF3A1A24)
                          : AppColors.lightPinkBlush,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: const AppIcon(
                      AppIconGlyph.checkCircleSolid,
                      size: 28,
                      color: AppColors.primaryMaroon,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Checkout Recorded',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ref: ${receipt.orderId} · ${receipt.lineCount} item(s)',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: subtleText,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF26232D)
                        : AppColors.softSurface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            'Total Paid',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: primaryText,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            Formatters.formatPhp(receipt.totalPaid),
                            style: AppTheme.tabularPriceStyle.copyWith(
                              fontSize: 17,
                            ),
                          ),
                        ],
                      ),
                      if (receipt.wholesaleSaved > 0) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Text(
                              'Wholesale Savings',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: subtleText,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '-${Formatters.formatPhp(receipt.wholesaleSaved)}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.inStockGreen,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            'Sync Status',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: subtleText,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            receipt.syncedImmediately
                                ? 'Synced to Cloud'
                                : 'Queued Offline',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: receipt.syncedImmediately
                                  ? AppColors.inStockGreen
                                  : AppColors.lowStockAmber,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark
                        ? const Color(0xFFA82443)
                        : AppColors.primaryMaroon,
                    foregroundColor: AppColors.pureWhite,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(merchandiseProvider);
    final info = ResponsiveInfo.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hPad = info.horizontalPadding;

    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final cardBg = isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final surfaceBg = isDark ? const Color(0xFF26232D) : AppColors.pureWhite;
    final accent = isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Smart Cart (${state.cartLineCount})',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: primaryText,
          ),
        ),
        actions: [
          if (state.cartItems.isNotEmpty)
            TextButton(
              onPressed: () {
                ref.read(merchandiseProvider.notifier).clearCart();
                AppSnackBar.info(context, 'Smart Cart cleared.');
              },
              style: TextButton.styleFrom(
                foregroundColor: accent,
              ),
              child: const Text('Clear'),
            ),
        ],
      ),
      body: AppPullToRefresh(
        onRefresh: () async {
          await ref.read(merchandiseProvider.notifier).refreshFromLocal();
          if (state.isOnline && state.pendingSyncCount > 0) {
            await ref.read(merchandiseProvider.notifier).syncPendingQueue();
          }
        },
        child: ResponsiveContentContainer(
          maxWidth: 780,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 130),
            children: [
              // Offline Sync Status Strip
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: state.isOnline
                            ? AppColors.inStockGreen
                            : AppColors.lowStockAmber,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        state.pendingSyncCount > 0
                            ? '${state.pendingSyncCount} offline order(s) waiting to sync'
                            : state.isOnline
                                ? 'Local inventory & cart synced'
                                : 'Offline mode active — orders save locally',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                      ),
                    ),
                    if (state.isSyncing)
                      const AppLoader(size: 18)
                    else if (state.pendingSyncCount > 0 && state.isOnline)
                      TextButton(
                        onPressed: () async {
                          final ok = await ref
                              .read(merchandiseProvider.notifier)
                              .syncPendingQueue();
                          if (ok && context.mounted) {
                            AppSnackBar.success(
                              context,
                              'Pending offline orders synced!',
                            );
                          }
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: accent,
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                        ),
                        child: const Text('Sync Now'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              if (state.cartItems.isEmpty)
                Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      AppIcon(
                        AppIconGlyph.cart,
                        size: 40,
                        color: subtleText,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Your Smart Cart is empty',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Add Per Kilo (Takal) rice, Sachet/Strip ties, or wholesale bundles to unlock automatic tier pricing.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: subtleText,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                ...state.cartItems.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _SmartCartItemCard(item: item),
                  ),
                ),
                const SizedBox(height: 6),
                // Order Breakdown Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      _SummaryRow(
                        label: 'Retail Subtotal',
                        value: Formatters.formatPhp(state.cartRetailSubtotal),
                        valueColor: primaryText,
                      ),
                      if (state.cartWholesaleSavings > 0) ...[
                        const SizedBox(height: 8),
                        _SummaryRow(
                          label: 'Automatic Wholesale Savings',
                          value: '-${Formatters.formatPhp(state.cartWholesaleSavings)}',
                          valueColor: AppColors.inStockGreen,
                        ),
                      ],
                      const SizedBox(height: 12),
                      Divider(
                        height: 1,
                        color: isDark
                            ? const Color(0xFF2E2A36)
                            : AppColors.hairlineBorder,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            'Payable Total',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: primaryText,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            Formatters.formatPhp(state.cartTotal),
                            style: AppTheme.tabularPriceStyle.copyWith(
                              fontSize: 20,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Checkout automatically deducts UOM-converted base units offline.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: subtleText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: state.cartItems.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 14),
                color: surfaceBg,
                child: ElevatedButton(
                  onPressed: () => _handleCheckout(context, ref),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark
                        ? const Color(0xFFA82443)
                        : AppColors.primaryMaroon,
                    foregroundColor: AppColors.pureWhite,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Confirm Checkout · ${Formatters.formatPhp(state.cartTotal)}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _SmartCartItemCard extends ConsumerWidget {
  final SmartCartItem item;

  const _SmartCartItemCard({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final innerBg = isDark ? const Color(0xFF26232D) : AppColors.pureWhite;
    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final accent = isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;

    final step = item.uom.supportsDecimals ? 0.25 : 1.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.skuCode,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: subtleText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.productName,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.variantLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: subtleText,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove item',
                onPressed: () => ref
                    .read(merchandiseProvider.notifier)
                    .removeFromCart(item.variantId),
                icon: AppIcon(
                  AppIconGlyph.delete,
                  size: 18,
                  color: subtleText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Wholesale tier status banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: item.isWholesaleApplied ? AppColors.inStockBg : innerBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                AppIcon(
                  item.isWholesaleApplied
                      ? AppIconGlyph.checkCircleSolid
                      : AppIconGlyph.label,
                  size: 15,
                  color: item.isWholesaleApplied
                      ? AppColors.inStockGreen
                      : accent,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    item.isWholesaleApplied
                        ? 'Wholesale tier active (${Formatters.formatPhp(item.wholesalePrice)}/${item.uom.shortUnit}) · Saved ${Formatters.formatPhp(item.wholesaleSavings)}'
                        : 'Add ${item.uom.supportsDecimals ? item.qtyNeededForWholesale.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '') : item.qtyNeededForWholesale.ceil()} more ${item.uom.shortUnit} for ${Formatters.formatPhp(item.wholesalePrice)}/${item.uom.shortUnit} wholesale',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: item.isWholesaleApplied
                          ? AppColors.inStockGreen
                          : primaryText,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              // Stepper controls
              Material(
                color: innerBg,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => ref
                      .read(merchandiseProvider.notifier)
                      .updateCartQuantity(item.variantId, item.quantity - step),
                  child: SizedBox(
                    width: 34,
                    height: 34,
                    child: Center(
                      child: AppIcon(
                        AppIconGlyph.minus,
                        size: 15,
                        color: primaryText,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  item.formattedQuantity,
                  style: AppTheme.tabularPriceStyle.copyWith(
                    fontSize: 14,
                    color: primaryText,
                  ),
                ),
              ),
              Material(
                color: innerBg,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => ref
                      .read(merchandiseProvider.notifier)
                      .updateCartQuantity(item.variantId, item.quantity + step),
                  child: SizedBox(
                    width: 34,
                    height: 34,
                    child: Center(
                      child: AppIcon(
                        AppIconGlyph.plus,
                        size: 15,
                        color: primaryText,
                      ),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (item.isWholesaleApplied)
                    Text(
                      Formatters.formatPhp(item.retailSubtotal),
                      style: TextStyle(
                        fontSize: 11.5,
                        decoration: TextDecoration.lineThrough,
                        color: subtleText,
                      ),
                    ),
                  Text(
                    Formatters.formatPhp(item.lineTotal),
                    style: AppTheme.tabularPriceStyle.copyWith(
                      fontSize: 16,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _SummaryRow({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;

    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: subtleText,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: AppTheme.tabularPriceStyle.copyWith(
            fontSize: 14.5,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
