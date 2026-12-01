import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/merchandise_models.dart';
import '../../providers/merchandise_providers.dart';
import '../../util/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/app_snack_bar.dart';
import '../../widgets/editorial_components.dart';

class MerchandiseProductDetailScreen extends ConsumerStatefulWidget {
  final String productId;

  const MerchandiseProductDetailScreen({
    super.key,
    required this.productId,
  });

  @override
  ConsumerState<MerchandiseProductDetailScreen> createState() =>
      _MerchandiseProductDetailScreenState();
}

class _MerchandiseProductDetailScreenState
    extends ConsumerState<MerchandiseProductDetailScreen> {
  String? _selectedVariantName;
  String? _selectedColorOrFlavor;
  String? _selectedNetQuantity;
  SellingUom? _selectedUom;

  double _quantity = 1.0;
  final TextEditingController _decimalQtyCtrl =
      TextEditingController(text: '1');

  static const List<double> _takalQuickWeights = [0.5, 1.0, 1.25, 2.5, 5.0];

  @override
  void dispose() {
    _decimalQtyCtrl.dispose();
    super.dispose();
  }

  void _syncSelectionsForProduct(MerchandiseProduct product) {
    if (product.variants.isEmpty) return;

    final variants = product.distinctVariantNames;
    if (_selectedVariantName == null ||
        !variants.contains(_selectedVariantName)) {
      _selectedVariantName = variants.first;
    }

    final colors = product.colorsForVariant(_selectedVariantName!);
    if (_selectedColorOrFlavor == null ||
        !colors.contains(_selectedColorOrFlavor)) {
      _selectedColorOrFlavor = colors.first;
    }

    final netQtys =
        product.netQuantitiesFor(_selectedVariantName!, _selectedColorOrFlavor!);
    if (_selectedNetQuantity == null ||
        !netQtys.contains(_selectedNetQuantity)) {
      _selectedNetQuantity = netQtys.first;
    }

    final uoms = product.uomsFor(
      _selectedVariantName!,
      _selectedColorOrFlavor!,
      _selectedNetQuantity!,
    );
    if (_selectedUom == null || !uoms.contains(_selectedUom)) {
      _selectedUom = uoms.first;
    }
  }

  void _setQuantity(double next, ProductVariant activeVariant) {
    final maxAllowed = activeVariant.stockQty > 0 ? activeVariant.stockQty : 1.0;
    final clamped = next.clamp(
      activeVariant.uom.supportsDecimals ? 0.25 : 1.0,
      maxAllowed,
    );
    final clean = activeVariant.uom.supportsDecimals
        ? double.parse(clamped.toStringAsFixed(2))
        : clamped.roundToDouble();
    setState(() {
      _quantity = clean;
      _decimalQtyCtrl.text = _formatQtyField(clean, activeVariant.uom);
    });
  }

  String _formatQtyField(double value, SellingUom uom) {
    if (!uom.supportsDecimals) return value.round().toString();
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value
        .toStringAsFixed(2)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }

  Future<void> _addToSmartCart(
    MerchandiseProduct product,
    ProductVariant variant,
  ) async {
    if (variant.isOutOfStock) {
      AppSnackBar.warning(context, 'This SKU is currently out of stock.');
      return;
    }
    await ref.read(merchandiseProvider.notifier).addToCart(
          product: product,
          variant: variant,
          quantity: _quantity,
        );
    if (!mounted) return;
    final qtyLabel = _formatQtyField(_quantity, variant.uom);
    AppSnackBar.success(
      context,
      'Added $qtyLabel ${variant.uom.shortUnit} of ${variant.variantName} to Smart Cart.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(merchandiseProvider);
    final product = state.productById(widget.productId);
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
    final accentBg =
        isDark ? const Color(0xFF3A1A24) : AppColors.lightPinkBlush;

    if (product == null || product.variants.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Product Details')),
        body: const Center(child: Text('Product not found in local catalog.')),
      );
    }

    _syncSelectionsForProduct(product);

    final category = state.categoryById(product.categoryId);
    final activeVariant = product.resolveVariant(
      variantName: _selectedVariantName!,
      colorOrFlavor: _selectedColorOrFlavor!,
      netQuantity: _selectedNetQuantity!,
      uom: _selectedUom!,
    );

    final variantNames = product.distinctVariantNames;
    final colors = product.colorsForVariant(activeVariant.variantName);
    final netQtys = product.netQuantitiesFor(
      activeVariant.variantName,
      activeVariant.colorOrFlavor,
    );
    final uoms = product.uomsFor(
      activeVariant.variantName,
      activeVariant.colorOrFlavor,
      activeVariant.netQuantity,
    );

    final isWholesale = _quantity >= activeVariant.wholesaleMinQty &&
        activeVariant.wholesalePrice < activeVariant.retailPrice;
    final effectiveUnitPrice =
        isWholesale ? activeVariant.wholesalePrice : activeVariant.retailPrice;
    final estimatedTotal = effectiveUnitPrice * _quantity;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Text(
          product.brand,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: primaryText,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                EditorialSquircleButton(
                  icon: AppIconGlyph.cart,
                  tooltip: 'Open Smart Cart',
                  size: 40,
                  backgroundColor: state.cartLineCount > 0
                      ? (isDark
                          ? const Color(0xFFA82443)
                          : AppColors.primaryMaroon)
                      : cardBg,
                  iconColor: state.cartLineCount > 0
                      ? AppColors.pureWhite
                      : primaryText,
                  onTap: () => context.push('/shopper/merchandise/cart'),
                ),
                if (state.cartLineCount > 0)
                  Positioned(
                    top: -3,
                    right: -3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.inkBlack,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${state.cartLineCount}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.pureWhite,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      body: AppPullToRefresh(
        onRefresh: () =>
            ref.read(merchandiseProvider.notifier).refreshFromLocal(),
        child: ResponsiveContentContainer(
          maxWidth: 820,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 120),
            children: [
              // 1. Pre-populated SEO Category Banner
              if (category != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: accentBg.withValues(alpha: isDark ? 0.50 : 0.60),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: surfaceBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: AppIcon(
                          category.iconGlyph,
                          size: 18,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              category.name,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: accent,
                              ),
                            ),
                            Text(
                              category.seoBannerTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: primaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // 2. Live SKU Header + Pricing + Stock Panel
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: surfaceBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            activeVariant.skuCode,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                              color: subtleText,
                            ),
                          ),
                        ),
                        const Spacer(),
                        _StockStatusPill(variant: activeVariant),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      product.name,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.35,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      activeVariant.summaryLabel,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: subtleText,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          Formatters.formatPhp(effectiveUnitPrice),
                          style: AppTheme.tabularPriceStyle.copyWith(
                            fontSize: 24,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '/ ${activeVariant.uom.label}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: subtleText,
                            ),
                          ),
                        ),
                        if (isWholesale) ...[
                          const SizedBox(width: 8),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              Formatters.formatPhp(activeVariant.retailPrice),
                              style: TextStyle(
                                fontSize: 13,
                                decoration: TextDecoration.lineThrough,
                                color: subtleText,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: isWholesale
                                ? AppColors.inStockBg
                                : surfaceBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Wholesale: ${Formatters.formatPhp(activeVariant.wholesalePrice)} '
                            '(min ${_formatQtyField(activeVariant.wholesaleMinQty, activeVariant.uom)} ${activeVariant.uom.shortUnit})',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isWholesale
                                  ? AppColors.inStockGreen
                                  : primaryText,
                            ),
                          ),
                        ),
                        if (activeVariant.baseUnitMultiplier != 1.0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: surfaceBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '1 ${activeVariant.uom.shortUnit} = '
                              '${activeVariant.baseUnitMultiplier == activeVariant.baseUnitMultiplier.roundToDouble() ? activeVariant.baseUnitMultiplier.toStringAsFixed(0) : activeVariant.baseUnitMultiplier.toStringAsFixed(2)} ${product.baseUnitLabel}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: subtleText,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3. Dynamic 4-Tier Chip Selectors: Variant -> Color/Flavor -> Net Qty -> UOM
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Configure Variant & Selling Unit',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _TierChipSelector<String>(
                      label: '1. Variant',
                      items: variantNames,
                      selected: activeVariant.variantName,
                      labelOf: (v) => v,
                      onSelect: (v) {
                        setState(() {
                          _selectedVariantName = v;
                          _selectedColorOrFlavor = null;
                          _selectedNetQuantity = null;
                          _selectedUom = null;
                          _quantity = 1.0;
                          _decimalQtyCtrl.text = '1';
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    _TierChipSelector<String>(
                      label: '2. Color / Flavor',
                      items: colors,
                      selected: activeVariant.colorOrFlavor,
                      labelOf: (v) => v,
                      onSelect: (v) {
                        setState(() {
                          _selectedColorOrFlavor = v;
                          _selectedNetQuantity = null;
                          _selectedUom = null;
                          _quantity = 1.0;
                          _decimalQtyCtrl.text = '1';
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    _TierChipSelector<String>(
                      label: '3. Net Quantity',
                      items: netQtys,
                      selected: activeVariant.netQuantity,
                      labelOf: (v) => v,
                      onSelect: (v) {
                        setState(() {
                          _selectedNetQuantity = v;
                          _selectedUom = null;
                          _quantity = 1.0;
                          _decimalQtyCtrl.text = '1';
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    _TierChipSelector<SellingUom>(
                      label: '4. Selling Unit (UOM)',
                      items: uoms,
                      selected: activeVariant.uom,
                      labelOf: (u) => u.label,
                      onSelect: (u) {
                        setState(() {
                          _selectedUom = u;
                          _quantity = 1.0;
                          _decimalQtyCtrl.text = '1';
                        });
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 4. Smart Quantity Selector (Decimal for Per Kilo / Integer Stepper for Packaged)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          activeVariant.uom.supportsDecimals
                              ? 'Weight Quantity (${activeVariant.uom.label})'
                              : 'Quantity (${activeVariant.uom.label})',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: primaryText,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Max: ${activeVariant.formattedStock}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: subtleText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (activeVariant.uom.supportsDecimals) ...[
                      Row(
                        children: [
                          _StepperSquareBtn(
                            icon: AppIconGlyph.minus,
                            onTap: () => _setQuantity(
                              _quantity - 0.25,
                              activeVariant,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _decimalQtyCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d*\.?\d{0,2}$'),
                                ),
                              ],
                              textAlign: TextAlign.center,
                              style: AppTheme.tabularPriceStyle.copyWith(
                                fontSize: 16,
                                color: primaryText,
                              ),
                              decoration: InputDecoration(
                                suffixText: activeVariant.uom.shortUnit,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                                fillColor: surfaceBg,
                              ),
                              onChanged: (raw) {
                                final parsed = double.tryParse(raw.trim());
                                if (parsed != null && parsed > 0) {
                                  setState(() {
                                    _quantity = parsed.clamp(
                                      0.1,
                                      activeVariant.stockQty > 0
                                          ? activeVariant.stockQty
                                          : 1.0,
                                    );
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          _StepperSquareBtn(
                            icon: AppIconGlyph.plus,
                            onTap: () => _setQuantity(
                              _quantity + 0.25,
                              activeVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _takalQuickWeights.map((w) {
                          final isSel = (_quantity - w).abs() < 0.01;
                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => _setQuantity(w, activeVariant),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isSel ? accentBg : surfaceBg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${_formatQtyField(w, activeVariant.uom)} kg',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isSel ? accent : primaryText,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ] else ...[
                      Row(
                        children: [
                          _StepperSquareBtn(
                            icon: AppIconGlyph.minus,
                            onTap: () => _setQuantity(
                              _quantity - 1,
                              activeVariant,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: surfaceBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_quantity.round()} ${activeVariant.uom.shortUnit}',
                              style: AppTheme.tabularPriceStyle.copyWith(
                                fontSize: 16,
                                color: primaryText,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          _StepperSquareBtn(
                            icon: AppIconGlyph.plus,
                            onTap: () => _setQuantity(
                              _quantity + 1,
                              activeVariant,
                            ),
                          ),
                          const Spacer(),
                          if (activeVariant.stockQty >=
                              activeVariant.wholesaleMinQty)
                            TextButton(
                              onPressed: () => _setQuantity(
                                activeVariant.wholesaleMinQty,
                                activeVariant,
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: accent,
                              ),
                              child: Text(
                                'Set Wholesale (${activeVariant.wholesaleMinQty.round()})',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 5. Concise Bullet Description & Local Aliases
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Product Highlights',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...product.descriptionBullets.map(
                      (bullet) => Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                bullet,
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.4,
                                  color: primaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (product.localAliases.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Local search terms: ${product.localAliases.join(', ')}',
                        style: TextStyle(
                          fontSize: 12,
                          color: subtleText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 14),
          color: isDark ? const Color(0xFF141218) : AppColors.pureWhite,
          child: ElevatedButton(
            onPressed: activeVariant.isOutOfStock
                ? null
                : () => _addToSmartCart(product, activeVariant),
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
              activeVariant.isOutOfStock
                  ? 'Out of Stock'
                  : 'Add to Smart Cart · ${Formatters.formatPhp(estimatedTotal)}',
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

class _StockStatusPill extends StatelessWidget {
  final ProductVariant variant;

  const _StockStatusPill({required this.variant});

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final String label;

    if (variant.isOutOfStock) {
      bg = AppColors.outOfStockBg;
      fg = AppColors.outOfStockRed;
      label = 'Out of Stock';
    } else if (variant.isLowStock) {
      bg = AppColors.lowStockBg;
      fg = AppColors.lowStockAmber;
      label = 'Low Stock: ${variant.formattedStock}';
    } else {
      bg = AppColors.inStockBg;
      fg = AppColors.inStockGreen;
      label = 'In Stock: ${variant.formattedStock}';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _TierChipSelector<T> extends StatelessWidget {
  final String label;
  final List<T> items;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelect;

  const _TierChipSelector({
    required this.label,
    required this.items,
    required this.selected,
    required this.labelOf,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final chipBg = isDark ? const Color(0xFF26232D) : AppColors.pureWhite;
    final selectedBg =
        isDark ? const Color(0xFFA82443) : AppColors.inkBlack;
    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: subtleText,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: items.map((item) {
            final isSel = item == selected;
            return Material(
              color: isSel ? selectedBg : chipBg,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onSelect(item),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Text(
                    labelOf(item),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isSel ? AppColors.pureWhite : primaryText,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _StepperSquareBtn extends StatelessWidget {
  final AppIconGlyph icon;
  final VoidCallback onTap;

  const _StepperSquareBtn({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF26232D) : AppColors.pureWhite;
    final fg = isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Center(
            child: AppIcon(icon, size: 18, color: fg),
          ),
        ),
      ),
    );
  }
}
