import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_enums.dart';
import '../../models/store_product_listing.dart';
import '../../providers/app_providers.dart';
import '../../providers/search_providers.dart';
import '../../util/formatters.dart';
import '../../widgets/availability_badge.dart';
import '../../widgets/editorial_components.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';

class ProductDetailsScreen extends ConsumerStatefulWidget {
  final String productId;
  final bool embedded;

  const ProductDetailsScreen({
    super.key,
    required this.productId,
    this.embedded = false,
  });

  @override
  ConsumerState<ProductDetailsScreen> createState() =>
      _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends ConsumerState<ProductDetailsScreen> {
  int _selectedStoreIdx = 0;

  @override
  Widget build(BuildContext context) {
    final bundleAsync = ref.watch(productDetailProvider(widget.productId));
    final coords = ref.watch(selectedLocationProvider);
    final savedIds = ref.watch(savedProductIdsProvider);
    final isSaved = savedIds.contains(widget.productId);
    final info = ResponsiveInfo.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark ? const Color(0xFF111014) : AppColors.pureWhite;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final bodyText = isDark ? const Color(0xFFC9C4D4) : const Color(0xFF2F3540);
    final borderColor =
        isDark ? const Color(0xFF2E2A36) : const Color(0xFFDFE2E8);

    void toggleSaved() {
      final next = {...savedIds};
      if (isSaved) {
        next.remove(widget.productId);
      } else {
        next.add(widget.productId);
      }
      ref.read(savedProductIdsProvider.notifier).state = next;
    }

    PreferredSizeWidget buildTopBar({bool showCompare = false}) {
      return AppBar(
        backgroundColor: pageBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        leadingWidth: widget.embedded ? 0 : 62,
        leading: widget.embedded
            ? null
            : Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Center(
                  child: EditorialSquircleButton(
                    icon: Icons.arrow_back_rounded,
                    size: 42,
                    tooltip: 'Back',
                    onTap: () => context.pop(),
                  ),
                ),
              ),
        actions: [
          if (showCompare) ...[
            Center(
              child: EditorialSquircleButton(
                icon: Icons.compare_arrows_rounded,
                size: 42,
                tooltip: 'Compare Prices',
                onTap: () =>
                    context.push('/shopper/compare/${widget.productId}'),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: EditorialSquircleButton(
                icon: isSaved
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                iconColor: isSaved ? AppColors.primaryMaroon : null,
                size: 42,
                tooltip: isSaved ? 'Remove from Watchlist' : 'Save Watchlist',
                onTap: toggleSaved,
              ),
            ),
          ),
        ],
      );
    }

    return bundleAsync.when(
      loading: () => Scaffold(
        backgroundColor: pageBg,
        appBar: buildTopBar(),
        body: const LoadingStateView(
          message: 'Loading live Marawi store prices...',
        ),
      ),
      error: (err, _) => Scaffold(
        backgroundColor: pageBg,
        appBar: buildTopBar(),
        body: ErrorStateView(
          message: AppException.fromError(err).userMessage,
          onRetry: () => ref.invalidate(productDetailProvider(widget.productId)),
        ),
      ),
      data: (bundle) {
        final product = bundle.product;
        final listings = [...bundle.storeListings]
          ..sort((a, b) => a.price.compareTo(b.price));

        final safeIdx = listings.isEmpty
            ? 0
            : _selectedStoreIdx.clamp(0, listings.length - 1);
        final selectedListing = listings.isNotEmpty ? listings[safeIdx] : null;
        final lowestPrice = listings.isNotEmpty ? listings.first.price : null;
        final highestPrice = listings.length > 1 ? listings.last.price : null;
        final activePrice = selectedListing?.price ?? lowestPrice;
        final hasSavings = activePrice != null &&
            highestPrice != null &&
            highestPrice > activePrice;
        final hasDescription = product.description != null &&
            product.description!.trim().isNotEmpty;

        final useSplit = !widget.embedded && info.width >= 840;
        final hPad = info.horizontalPadding;

        // 1. Clean Pure-White Studio Product Stage (zero edge cropping!)
        final studioProductStage = Container(
          color: pageBg,
          padding: EdgeInsets.symmetric(
            horizontal: info.isUltraCompact ? 20 : 32,
            vertical: info.isUltraCompact ? 8 : 16,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: useSplit ? 420 : 320,
                maxHeight: useSplit ? 420 : (info.isUltraCompact ? 180 : 280),
              ),
              child: AspectRatio(
                aspectRatio: 1,
                child: ProductImageView(
                  imageUrl: product.primaryImageUrl,
                  productName: product.name,
                  width: double.infinity,
                  height: double.infinity,
                  fit: BoxFit.contain,
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
        );

        // 2. Reference-style Horizontal Variant / Store Card Strip + Editorial Details
        final detailsSection = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section Title ("Stores" — matching "Flavor" in reference)
            Text(
              listings.isEmpty ? 'Store Availability' : 'Stores',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: primaryText,
              ),
            ),
            const SizedBox(height: 10),

            // Horizontal Bordered Store Cards with Top-Right Corner Ribbon Badge
            SizedBox(
              height: 156 * info.textScaleBoost,
              child: listings.isEmpty
                  ? ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _ReferenceStoreVariantCard(
                          ribbonText: 'Watchlist',
                          ribbonColor: AppColors.inkBlack,
                          title: 'No Store Listings Yet',
                          subtitle: 'Tap heart to track',
                          imageUrl: product.primaryImageUrl,
                          productName: product.name,
                          selected: true,
                          isDark: isDark,
                          borderColor: borderColor,
                          onTap: toggleSaved,
                        ),
                      ],
                    )
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: listings.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, idx) {
                        final l = listings[idx];
                        final isBest = idx == 0;
                        final ribbonText = isBest
                            ? 'Best Price'
                            : (l.availability == AvailabilityStatus.inStock
                                ? 'In Stock'
                                : l.availability == AvailabilityStatus.lowStock
                                    ? 'Low Stock'
                                    : 'Out');
                        final ribbonColor = isBest
                            ? AppColors.primaryMaroon
                            : AppColors.inkBlack;

                        return _ReferenceStoreVariantCard(
                          ribbonText: ribbonText,
                          ribbonColor: ribbonColor,
                          title: l.storeName,
                          subtitle: Formatters.formatPhp(l.price),
                          imageUrl: product.primaryImageUrl,
                          productName: product.name,
                          selected: idx == safeIdx,
                          isDark: isDark,
                          borderColor: borderColor,
                          onTap: () => setState(() => _selectedStoreIdx = idx),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 18),

            // Availability Meta Row (single clean storefront icon)
            Row(
              children: [
                Icon(
                  listings.isNotEmpty
                      ? Icons.storefront_rounded
                      : Icons.storefront_outlined,
                  size: 17,
                  color: listings.isNotEmpty
                      ? AppColors.primaryMaroon
                      : AppColors.mutedSlate,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    listings.isEmpty
                        ? '0 active Marawi stores'
                        : '${listings.length} verified store${listings.length == 1 ? '' : 's'} nearby',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: primaryText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Heavy Bold Editorial Product Title (matching "Roctane Energy Gel")
            Text(
              product.name,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: info.isUltraCompact ? 24 : 29,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.7,
                height: 1.12,
                color: primaryText,
              ),
            ),
            const SizedBox(height: 8),

            // Subtitle Row: Brand / Model + Bold Tabular Price (matching tagline row)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 6,
              children: [
                Text(
                  product.modelNumber != null &&
                          product.modelNumber!.trim().isNotEmpty
                      ? '${product.brand} • ${product.modelNumber!.trim()}'
                      : (product.brand.trim().isNotEmpty
                          ? product.brand
                          : 'Marawi & MSU Local Listing'),
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: bodyText,
                  ),
                ),
                if (activePrice != null) ...[
                  Text(
                    Formatters.formatPhp(activePrice),
                    style: AppTheme.tabularPriceStyle.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryMaroon,
                    ),
                  ),
                  if (hasSavings)
                    Text(
                      Formatters.formatPhp(highestPrice),
                      style: const TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.mutedSlate,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                ],
              ],
            ),
            const SizedBox(height: 14),

            // Clean Spacious Description Copy (exact reference rhythm)
            Text(
              hasDescription
                  ? product.description!.trim()
                  : 'Compare live availability and verified pricing for ${product.name} across participating MSU Main Campus and Marawi City stores.',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 15,
                height: 1.58,
                fontWeight: FontWeight.w400,
                color: bodyText,
              ),
            ),

            // Detailed Store Offers Section (when stores exist)
            if (listings.isNotEmpty) ...[
              const SizedBox(height: 26),
              Text(
                'Marawi & MSU Store Offers (${listings.length})',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 12),
              ...listings.asMap().entries.map((entry) {
                final idx = entry.key;
                final listing = entry.value;
                final distMeters = Geolocator.distanceBetween(
                  coords.latitude,
                  coords.longitude,
                  listing.latitude,
                  listing.longitude,
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _StoreOfferCard(
                    listing: listing,
                    isBestPrice: idx == 0,
                    isSelected: idx == safeIdx,
                    distanceMeters: distMeters,
                    borderColor: borderColor,
                    onTapStore: () =>
                        context.push('/shopper/store/${listing.storeId}'),
                  ),
                );
              }),
            ],
          ],
        );

        // Sticky Bottom Action Bar
        final bottomBar = selectedListing != null
            ? SafeArea(
                top: false,
                child: Container(
                  padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 14),
                  decoration: BoxDecoration(
                    color: pageBg,
                    border: Border(top: BorderSide(color: borderColor)),
                  ),
                  child: ResponsiveContentContainer(
                    maxWidth: 720,
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => context.push(
                              '/shopper/store/${selectedListing.storeId}',
                            ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 50),
                              side: BorderSide(color: borderColor, width: 1.2),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: Icon(
                              Icons.storefront_rounded,
                              size: 18,
                              color: primaryText,
                            ),
                            label: Text(
                              'View Store',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: primaryText,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              if (listings.length >= 2) {
                                context.push(
                                  '/shopper/compare/${widget.productId}',
                                );
                              } else {
                                context.push(
                                  '/shopper/store/${selectedListing.storeId}',
                                );
                              }
                            },
                            icon: Icon(
                              listings.length >= 2
                                  ? Icons.compare_arrows_rounded
                                  : Icons.near_me_rounded,
                              size: 19,
                            ),
                            label: Text(
                              listings.length >= 2
                                  ? 'Compare ${listings.length} Stores'
                                  : 'Get Store Directions',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : null;

        return Scaffold(
          backgroundColor: pageBg,
          appBar: buildTopBar(showCompare: listings.length >= 2),
          bottomNavigationBar: bottomBar,
          body: SafeArea(
            top: false,
            child: ResponsiveContentContainer(
              maxWidth: 1200,
              child: useSplit
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 44,
                          child: SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(hPad, 16, 12, 32),
                            child: studioProductStage,
                          ),
                        ),
                        Expanded(
                          flex: 56,
                          child: SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(16, 16, hPad, 32),
                            child: detailsSection,
                          ),
                        ),
                      ],
                    )
                  : SingleChildScrollView(
                      padding: EdgeInsets.only(bottom: selectedListing != null ? 24 : 36),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          studioProductStage,
                          Padding(
                            padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 16),
                            child: detailsSection,
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// Crisp bordered vertical card with a flush top-right corner ribbon tag,
/// directly inspired by the Flavor variant cards in the reference image.
class _ReferenceStoreVariantCard extends StatelessWidget {
  final String ribbonText;
  final Color ribbonColor;
  final String title;
  final String subtitle;
  final String? imageUrl;
  final String productName;
  final bool selected;
  final bool isDark;
  final Color borderColor;
  final VoidCallback onTap;

  const _ReferenceStoreVariantCard({
    required this.ribbonText,
    required this.ribbonColor,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.productName,
    required this.selected,
    required this.isDark,
    required this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? const Color(0xFF1C1A21) : AppColors.pureWhite;
    final activeBorder = isDark ? AppColors.primaryMaroon : AppColors.inkBlack;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 118,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? activeBorder : borderColor,
              width: selected ? 1.8 : 1.0,
            ),
          ),
          child: Stack(
            children: [
              // Flush top-right corner badge (matching "+Caffeine" tag)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: ribbonColor,
                    borderRadius: const BorderRadius.only(
                      topRight: Radius.circular(8),
                      bottomLeft: Radius.circular(6),
                    ),
                  ),
                  child: Text(
                    ribbonText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      color: AppColors.pureWhite,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 26, 8, 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SizedBox(
                      width: 50,
                      height: 50,
                      child: ProductImageView(
                        imageUrl: imageUrl,
                        productName: productName,
                        width: 50,
                        height: 50,
                        fit: BoxFit.contain,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: primaryText,
                        height: 1.2,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? AppColors.primaryMaroon
                            : AppColors.mutedSlate,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoreOfferCard extends StatelessWidget {
  final StoreProductListing listing;
  final bool isBestPrice;
  final bool isSelected;
  final double distanceMeters;
  final Color borderColor;
  final VoidCallback onTapStore;

  const _StoreOfferCard({
    required this.listing,
    required this.isBestPrice,
    required this.isSelected,
    required this.distanceMeters,
    required this.borderColor,
    required this.onTapStore,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final distLabel = distanceMeters < 1000
        ? '${distanceMeters.round()} m away'
        : '${(distanceMeters / 1000).toStringAsFixed(1)} km away';

    return Material(
      color: isDark ? const Color(0xFF1C1A21) : AppColors.pureWhite,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTapStore,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? (isDark ? AppColors.primaryMaroon : AppColors.inkBlack)
                  : borderColor,
              width: isSelected ? 1.6 : 1.0,
            ),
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
                        if (isBestPrice)
                          Container(
                            margin: const EdgeInsets.only(bottom: 5),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryMaroon,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'BEST PRICE',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                color: AppColors.pureWhite,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        Text(
                          listing.storeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: primaryText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${listing.barangay} • $distLabel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    Formatters.formatPhp(listing.price),
                    style: AppTheme.tabularPriceStyle.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: primaryText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: AvailabilityBadge(
                      status: listing.availability,
                      stockQuantity: listing.stockQuantity,
                      isStale: listing.isStale,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    Formatters.formatRelativeUpdate(listing.lastUpdatedAt),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
