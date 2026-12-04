import 'dart:ui' show PointerDeviceKind;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_enums.dart';
import '../../models/chat_models.dart';
import '../../models/product_model.dart';
import '../../models/store_product_listing.dart';
import '../../providers/app_providers.dart';
import '../../providers/chat_providers.dart';
import '../../providers/search_providers.dart';
import '../../util/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/app_snack_bar.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';
import 'widgets/product_store_route_map.dart';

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
  final PageController _galleryController = PageController();
  int _selectedStoreIdx = 0;
  int _currentImageIdx = 0;
  bool _openingChat = false;

  @override
  void didUpdateWidget(covariant ProductDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.productId != widget.productId) {
      _selectedStoreIdx = 0;
      _currentImageIdx = 0;
      if (_galleryController.hasClients) {
        _galleryController.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _galleryController.dispose();
    super.dispose();
  }

  void _toggleSaved(Set<String> savedIds) {
    final next = {...savedIds};
    final added = !next.contains(widget.productId);
    if (added) {
      next.add(widget.productId);
    } else {
      next.remove(widget.productId);
    }
    ref.read(savedProductIdsProvider.notifier).state = next;

    if (added) {
      AppSnackBar.success(
        context,
        'Saved to your Price Watchlist',
        duration: const Duration(seconds: 2),
      );
    } else {
      AppSnackBar.info(
        context,
        'Removed from your Price Watchlist',
        duration: const Duration(seconds: 2),
      );
    }
  }

  void _handleBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/shopper/home');
    }
  }

  Future<void> _openChatWithSeller({
    required StoreProductListing listing,
    required ProductModel product,
    required String productName,
    required String? productImageUrl,
    required double? productPrice,
  }) async {
    if (_openingChat) return;
    setState(() => _openingChat = true);
    try {
      final conv =
          await ref.read(chatRepositoryProvider).getOrCreateConversation(
                storeId: listing.storeId,
                storeName: listing.storeName,
                storeLogoUrl: listing.storeLogoUrl,
                productId: product.id,
                productName: productName,
                productImageUrl: productImageUrl,
                productPrice: productPrice,
              );
      if (!mounted) return;
      await context.push(
        '/chat/${conv.id}',
        extra: ChatRoomLaunchArgs(conversation: conv, isMerchant: false),
      );
      if (mounted) {
        ref.invalidate(chatConversationsProvider(false));
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.error(context, AppException.fromError(e).userMessage);
      }
    } finally {
      if (mounted) setState(() => _openingChat = false);
    }
  }

  List<String?> _resolveGalleryImages(
    List<String> bundleImages,
    ProductModel product,
  ) {
    final seen = <String>{};
    final urls = <String?>[];
    for (final raw in bundleImages) {
      final clean = raw.trim();
      if (clean.isNotEmpty && seen.add(clean)) {
        urls.add(clean);
      }
    }
    final primary = product.primaryImageUrl?.trim();
    if (urls.isEmpty && primary != null && primary.isNotEmpty) {
      urls.add(primary);
    }
    if (urls.isEmpty) {
      urls.add(null);
    }
    return urls;
  }

  void _openLightbox({
    required List<String?> images,
    required int initialIndex,
    required String productName,
    required String categoryName,
  }) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black.withValues(alpha: 0.94),
        pageBuilder: (_, __, ___) => _ProductImageLightbox(
          images: images,
          initialIndex: initialIndex,
          productName: productName,
          categoryName: categoryName,
        ),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          ),
          child: child,
        ),
      ),
    );
  }

  Map<String, dynamic>? _resolveActivePhotoDetail(
    ProductModel product,
    int imageIndex,
    String? imageUrl,
  ) {
    final raw = product.specifications['photo_details'];
    if (raw is! List || raw.isEmpty) return null;

    final entries = <Map<String, dynamic>>[];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        entries.add(item);
      } else if (item is Map) {
        entries.add(item.map((k, v) => MapEntry(k.toString(), v)));
      }
    }
    if (entries.isEmpty) return null;

    final cleanUrl = imageUrl?.trim();
    if (cleanUrl != null && cleanUrl.isNotEmpty) {
      for (final entry in entries) {
        if (entry['image_url']?.toString().trim() == cleanUrl) {
          return entry;
        }
      }
    }

    for (final entry in entries) {
      final sortOrder = (entry['sort_order'] as num?)?.toInt();
      if (sortOrder == imageIndex) return entry;
    }

    if (imageIndex >= 0 && imageIndex < entries.length) {
      return entries[imageIndex];
    }
    return null;
  }

  List<({String label, String value})> _extractSpecTags(
    ProductModel product, {
    Map<String, dynamic>? activePhotoDetail,
  }) {
    final specs = <({String label, String value})>[];
    final map = product.specifications;

    void addIfPresent(String label, dynamic raw) {
      final val = raw?.toString().trim();
      if (val != null && val.isNotEmpty) {
        specs.add((label: label, value: val));
      }
    }

    final variantVal = activePhotoDetail != null
        ? activePhotoDetail['variant']
        : map['variant'];
    final colorVal = activePhotoDetail != null
        ? activePhotoDetail['color']
        : map['color'];
    final typeVal = activePhotoDetail != null
        ? activePhotoDetail['type']
        : map['type'];

    addIfPresent('Variant', variantVal);
    addIfPresent('Color', colorVal);
    addIfPresent('Type', typeVal);
    if (product.unit.trim().isNotEmpty &&
        product.unit.trim().toLowerCase() != 'piece') {
      addIfPresent('Unit', product.unit);
    }
    addIfPresent('Model', product.modelNumber);

    // Include any additional merchant-defined specification entries
    for (final entry in map.entries) {
      final keyLower = entry.key.trim().toLowerCase();
      if (keyLower == 'variant' ||
          keyLower == 'color' ||
          keyLower == 'type' ||
          keyLower == 'photo_details') {
        continue;
      }
      final val = entry.value?.toString().trim();
      if (val != null && val.isNotEmpty) {
        final formattedKey = entry.key.trim().isEmpty
            ? 'Spec'
            : entry.key.trim()[0].toUpperCase() + entry.key.trim().substring(1);
        specs.add((label: formattedKey, value: val));
      }
    }
    return specs;
  }

  @override
  Widget build(BuildContext context) {
    final bundleAsync = ref.watch(productDetailProvider(widget.productId));
    final savedIds = ref.watch(savedProductIdsProvider);
    final isSaved = savedIds.contains(widget.productId);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final info = ResponsiveInfo.of(context);
    final hPad = info.horizontalPadding;
    final pageBg = isDark ? const Color(0xFF121116) : AppColors.pureWhite;
    final surfaceTone =
        isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final bodyText =
        isDark ? const Color(0xFFC2BCCB) : const Color(0xFF3E3E44);
    final subtleText = isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final dividerColor =
        isDark ? const Color(0xFF2B2833) : const Color(0xFFEDEDEF);
    final accentColor =
        isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;
    final topBarBg = isDark
        ? const Color(0xFF1C1A21).withValues(alpha: 0.90)
        : AppColors.pureWhite.withValues(alpha: 0.92);

    Widget buildFloatingTopBar({required bool showCompare}) {
      return Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 8),
            child: Row(
              children: [
                if (!widget.embedded)
                  _FloatingIconButton(
                    icon: AppIconGlyph.arrowBack,
                    tooltip: 'Back',
                    backgroundColor: topBarBg,
                    iconColor: primaryText,
                    onTap: _handleBack,
                  )
                else
                  const SizedBox(width: 44, height: 44),
                const Spacer(),
                if (showCompare) ...[
                  _FloatingIconButton(
                    icon: AppIconGlyph.compareArrows,
                    tooltip: 'Compare store prices',
                    backgroundColor: topBarBg,
                    iconColor: primaryText,
                    onTap: () =>
                        context.push('/shopper/compare/${widget.productId}'),
                  ),
                  const SizedBox(width: 8),
                ],
                _FloatingIconButton(
                  icon: isSaved ? AppIconGlyph.heartSolid : AppIconGlyph.heart,
                  tooltip:
                      isSaved ? 'Remove from Watchlist' : 'Save to Watchlist',
                  backgroundColor: topBarBg,
                  iconColor: isSaved ? AppColors.primaryMaroon : primaryText,
                  onTap: () => _toggleSaved(savedIds),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return bundleAsync.when(
      skipLoadingOnRefresh: true,
      skipLoadingOnReload: true,
      loading: () => Scaffold(
        backgroundColor: pageBg,
        body: Stack(
          children: [
            const LoadingStateView(message: 'Loading product details...'),
            buildFloatingTopBar(showCompare: false),
          ],
        ),
      ),
      error: (err, _) => Scaffold(
        backgroundColor: pageBg,
        body: Stack(
          children: [
            ErrorStateView(
              message: AppException.fromError(err).userMessage,
              onRetry: () =>
                  ref.invalidate(productDetailProvider(widget.productId)),
            ),
            buildFloatingTopBar(showCompare: false),
          ],
        ),
      ),
      data: (bundle) {
        final product = bundle.product;
        final listings = bundle.storeListings;
        final safeStoreIdx = listings.isEmpty
            ? 0
            : _selectedStoreIdx.clamp(0, listings.length - 1);
        final selectedListing =
            listings.isNotEmpty ? listings[safeStoreIdx] : null;

        final galleryImages = _resolveGalleryImages(bundle.imageUrls, product);
        final safeImageIdx =
            _currentImageIdx.clamp(0, galleryImages.length - 1);
        final activePhotoDetail = _resolveActivePhotoDetail(
          product,
          safeImageIdx,
          galleryImages[safeImageIdx],
        );

        final photoName = activePhotoDetail?['name']?.toString().trim();
        final photoBrand = activePhotoDetail?['brand']?.toString().trim();
        final photoPrice = (activePhotoDetail?['price'] as num?)?.toDouble();
        final photoStock = (activePhotoDetail?['stock'] as num?)?.toInt();
        final photoDescription =
            activePhotoDetail?['description']?.toString().trim();

        final activeProductName =
            (photoName != null && photoName.isNotEmpty)
                ? photoName
                : product.name;
        final activeBrand =
            (photoBrand != null && photoBrand.isNotEmpty)
                ? photoBrand
                : product.brand;
        final activePrice = photoPrice ?? selectedListing?.price;
        final activeStockQty = photoStock ?? selectedListing?.stockQuantity;
        final activeAvailability = photoStock != null
            ? (photoStock <= 0
                ? AvailabilityStatus.outOfStock
                : (photoStock <= 5
                    ? AvailabilityStatus.lowStock
                    : AvailabilityStatus.inStock))
            : (selectedListing?.availability ?? AvailabilityStatus.inStock);

        final highestPrice = listings.isNotEmpty
            ? listings.map((e) => e.price).reduce((a, b) => a > b ? a : b)
            : null;
        final hasSavings = activePrice != null &&
            highestPrice != null &&
            highestPrice > activePrice;

        final specs = _extractSpecTags(
          product,
          activePhotoDetail: activePhotoDetail,
        );
        final resolvedDescription =
            (photoDescription != null && photoDescription.isNotEmpty)
                ? photoDescription
                : product.description?.trim();
        final hasDescription =
            resolvedDescription != null && resolvedDescription.isNotEmpty;
        final useSplit = (info.isExpanded || info.isLarge) && !widget.embedded;

        // 1. Swipeable Multi-Image Product Gallery Carousel
        final galleryHeight = useSplit ? 430.0 : (info.isUltraCompact ? 270.0 : 340.0);
        final galleryWidget = Container(
          height: galleryHeight,
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: surfaceTone,
            borderRadius: useSplit
                ? BorderRadius.circular(22)
                : const BorderRadius.only(
                    bottomLeft: Radius.circular(24),
                    bottomRight: Radius.circular(24),
                  ),
          ),
          child: Stack(
            children: [
              ScrollConfiguration(
                behavior: _GalleryScrollBehavior(),
                child: PageView.builder(
                  controller: _galleryController,
                  itemCount: galleryImages.length,
                  onPageChanged: (idx) {
                    if (mounted) setState(() => _currentImageIdx = idx);
                  },
                  itemBuilder: (context, idx) {
                    final imgUrl = galleryImages[idx];
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _openLightbox(
                        images: galleryImages,
                        initialIndex: idx,
                        productName: product.name,
                        categoryName: bundle.categoryName,
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          18,
                          useSplit ? 20 : MediaQuery.paddingOf(context).top + 56,
                          18,
                          36,
                        ),
                        child: Center(
                          child: ProductImageView(
                            imageUrl: imgUrl,
                            productName: product.name,
                            categoryName: bundle.categoryName,
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.contain,
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Bottom pagination dots (when > 1 image)
              if (galleryImages.length > 1)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 14,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(galleryImages.length, (idx) {
                      final active = idx == safeImageIdx;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: active ? 20 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.primaryMaroon
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.28)
                                  : Colors.black.withValues(alpha: 0.18)),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      );
                    }),
                  ),
                ),

              // Bottom-right "1 / N" pill badge (or tap-to-zoom indicator)
              Positioned(
                right: 14,
                bottom: 12,
                child: GestureDetector(
                  onTap: () => _openLightbox(
                    images: galleryImages,
                    initialIndex: safeImageIdx,
                    productName: product.name,
                    categoryName: bundle.categoryName,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF121116).withValues(alpha: 0.82)
                          : AppColors.inkBlack.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      galleryImages.length > 1
                          ? '${safeImageIdx + 1} / ${galleryImages.length}'
                          : 'Tap to zoom',
                      style: const TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.pureWhite,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

        // 2, 3, 4. Core Product Info + Store Profile + Embedded Map & Get Direction
        final contentBody = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Eyebrow: Brand • Category (updates dynamically per photo)
            Text(
              _buildEyebrowText(activeBrand, bundle.categoryName),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
                color: subtleText,
              ),
            ),
            const SizedBox(height: 6),

            // Product Title (Headline — switches dynamically per photo when defined)
            Text(
              activeProductName,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: info.isUltraCompact ? 23 : 27,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                height: 1.15,
                color: primaryText,
              ),
            ),
            const SizedBox(height: 14),

            // Price & Explicit Stock Availability Badge
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                if (activePrice != null)
                  Text(
                    Formatters.formatPhp(activePrice),
                    style: AppTheme.tabularPriceStyle.copyWith(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: accentColor,
                    ),
                  )
                else
                  Text(
                    'Price unavailable',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: subtleText,
                    ),
                  ),
                if (hasSavings)
                  Text(
                    Formatters.formatPhp(highestPrice),
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: subtleText,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                if (selectedListing != null || photoStock != null)
                  _StockAvailabilityPill(
                    status: activeAvailability,
                    stockQuantity: activeStockQty,
                    isDark: isDark,
                  ),
              ],
            ),

            // Product Specifications (Variant, Color, Type, Unit, Model)
            if (specs.isNotEmpty) ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: specs.map((spec) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: surfaceTone,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${spec.label}: ',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: subtleText,
                            ),
                          ),
                          TextSpan(
                            text: spec.value,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: primaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],

            const SizedBox(height: 20),
            Divider(height: 1, thickness: 1, color: dividerColor),
            const SizedBox(height: 18),

            // Product Description
            Text(
              'Product Details',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
                color: primaryText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              hasDescription
                  ? resolvedDescription
                  : 'Compare live stock availability and verified pricing for ${product.name} across participating Marawi City and MSU Main Campus stores.',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 14.5,
                height: 1.6,
                fontWeight: FontWeight.w400,
                color: bodyText,
              ),
            ),
            if (selectedListing?.merchantNote != null &&
                selectedListing!.merchantNote!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: surfaceTone,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppIcon(
                      AppIconGlyph.notes,
                      size: 16,
                      color: subtleText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        selectedListing.merchantNote!.trim(),
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 13,
                          height: 1.45,
                          color: bodyText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 22),
            Divider(height: 1, thickness: 1, color: dividerColor),
            const SizedBox(height: 20),

            // Optional Multi-Store Selector Strip when > 1 store sells this product
            if (listings.length > 1) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Available at ${listings.length} Stores',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: primaryText,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        context.push('/shopper/compare/${widget.productId}'),
                    style: TextButton.styleFrom(
                      foregroundColor: accentColor,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 36),
                    ),
                    child: const Text(
                      'Compare All',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 62,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: listings.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final l = listings[idx];
                    final selected = idx == safeStoreIdx;
                    return Material(
                      color: selected
                          ? (isDark
                              ? AppColors.primaryMaroon
                              : AppColors.inkBlack)
                          : surfaceTone,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        onTap: () => setState(() => _selectedStoreIdx = idx),
                        borderRadius: BorderRadius.circular(14),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.storeName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? AppColors.pureWhite
                                      : primaryText,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${Formatters.formatPhp(l.price)}${idx == 0 ? ' • Best' : ''}',
                                maxLines: 1,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: selected
                                      ? AppColors.pureWhite
                                          .withValues(alpha: 0.85)
                                      : accentColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 18),
            ],

            // 3. Store Profile & Aligned "View Store" Action Row
            if (selectedListing != null) ...[
              Text(
                'Sold By',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 10),
              _StoreProfileActionCard(
                listing: selectedListing,
                isDark: isDark,
                surfaceTone: surfaceTone,
                primaryText: primaryText,
                subtleText: subtleText,
                accentColor: accentColor,
                openingChat: _openingChat,
                onChatSeller: () => _openChatWithSeller(
                  listing: selectedListing,
                  product: product,
                  productName: activeProductName,
                  productImageUrl:
                      galleryImages[safeImageIdx] ?? product.primaryImageUrl,
                  productPrice: activePrice,
                ),
                onViewStore: () =>
                    context.push('/shopper/store/${selectedListing.storeId}'),
              ),
              const SizedBox(height: 24),

              // 4. Interactive Map & Turn-by-Turn Store Directions
              Builder(
                builder: (context) {
                  final buyerCoords = ref.watch(selectedLocationProvider);
                  return ProductStoreRouteMap(
                    key: ValueKey('route-map-${selectedListing.storeId}'),
                    storeName: selectedListing.storeName,
                    storeAddress: selectedListing.formattedAddress,
                    storeLatitude: selectedListing.latitude,
                    storeLongitude: selectedListing.longitude,
                    fallbackOriginLatitude: buyerCoords.latitude,
                    fallbackOriginLongitude: buyerCoords.longitude,
                  );
                },
              ),
            ] else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: surfaceTone,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    AppIcon(
                      AppIconGlyph.shop,
                      size: 24,
                      color: subtleText,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'No Active Store Listings Yet',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: primaryText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Check back soon as local Marawi merchants update their inventory.',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 13,
                              color: subtleText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );

        Future<void> refreshProduct() async {
          try {
            final _ = await ref
                .refresh(productDetailProvider(widget.productId).future);
          } catch (_) {}
        }

        return Scaffold(
          backgroundColor: pageBg,
          body: Stack(
            children: [
              AppPullToRefresh(
                topOffset: MediaQuery.paddingOf(context).top + 54,
                onRefresh: refreshProduct,
                child: ResponsiveContentContainer(
                  maxWidth: 1200,
                  child: useSplit
                      ? SafeArea(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 45,
                                child: SingleChildScrollView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: EdgeInsets.fromLTRB(
                                    hPad,
                                    64,
                                    16,
                                    32,
                                  ),
                                  child: galleryWidget,
                                ),
                              ),
                              Expanded(
                                flex: 55,
                                child: SingleChildScrollView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: EdgeInsets.fromLTRB(
                                    16,
                                    64,
                                    hPad,
                                    40,
                                  ),
                                  child: contentBody,
                                ),
                              ),
                            ],
                          ),
                        )
                      : SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.only(
                            bottom: MediaQuery.paddingOf(context).bottom + 36,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              galleryWidget,
                              Padding(
                                padding:
                                    EdgeInsets.fromLTRB(hPad, 20, hPad, 0),
                                child: contentBody,
                              ),
                            ],
                          ),
                        ),
                ),
              ),

              // Sticky/Floating Top Navigation Header (Pinned Top-Left Back Button)
              buildFloatingTopBar(showCompare: listings.length >= 2),
            ],
          ),
        );
      },
    );
  }

  String _buildEyebrowText(String brand, String categoryName) {
    final parts = <String>[];
    if (brand.trim().isNotEmpty &&
        brand.trim().toLowerCase() != 'generic') {
      parts.add(brand.trim());
    }
    if (categoryName.trim().isNotEmpty) {
      parts.add(categoryName.trim());
    }
    return parts.isNotEmpty ? parts.join(' • ') : 'Local Store Listing';
  }
}

class _FloatingIconButton extends StatelessWidget {
  final AppIconGlyph icon;
  final String tooltip;
  final Color backgroundColor;
  final Color iconColor;
  final VoidCallback onTap;

  const _FloatingIconButton({
    required this.icon,
    required this.tooltip,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: AppIcon(icon, size: 20, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}

class _StockAvailabilityPill extends StatelessWidget {
  final AvailabilityStatus status;
  final int? stockQuantity;
  final bool isDark;

  const _StockAvailabilityPill({
    required this.status,
    required this.stockQuantity,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final isOut = status == AvailabilityStatus.outOfStock ||
        (stockQuantity != null && stockQuantity! <= 0);
    final isLow = !isOut &&
        (status == AvailabilityStatus.lowStock ||
            (stockQuantity != null && stockQuantity! <= 5));

    final Color bg;
    final Color fg;
    final AppIconGlyph icon;
    final String label;

    if (isOut) {
      bg = isDark ? const Color(0xFF3A1A20) : AppColors.outOfStockBg;
      fg = isDark ? const Color(0xFFFF8A9B) : AppColors.outOfStockRed;
      icon = AppIconGlyph.cancelCircle;
      label = 'Out of Stock';
    } else if (isLow) {
      bg = isDark ? const Color(0xFF382C14) : AppColors.lowStockBg;
      fg = isDark ? const Color(0xFFFFC56D) : AppColors.lowStockAmber;
      icon = AppIconGlyph.warning;
      label = stockQuantity != null
          ? 'Low Stock: $stockQuantity available'
          : 'Low Stock';
    } else {
      bg = isDark ? const Color(0xFF153123) : AppColors.inStockBg;
      fg = isDark ? const Color(0xFF6CE5A0) : AppColors.inStockGreen;
      icon = AppIconGlyph.checkCircle;
      label = stockQuantity != null
          ? 'In Stock: $stockQuantity available'
          : 'In Stock';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 14, color: fg),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _StoreProfileActionCard extends StatelessWidget {
  final StoreProductListing listing;
  final bool isDark;
  final Color surfaceTone;
  final Color primaryText;
  final Color subtleText;
  final Color accentColor;
  final bool openingChat;
  final VoidCallback onChatSeller;
  final VoidCallback onViewStore;

  const _StoreProfileActionCard({
    required this.listing,
    required this.isDark,
    required this.surfaceTone,
    required this.primaryText,
    required this.subtleText,
    required this.accentColor,
    required this.openingChat,
    required this.onChatSeller,
    required this.onViewStore,
  });

  bool _isValidHttpUrl(String? raw) {
    if (raw == null) return false;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  /// Parses common operating hours strings (e.g. "8:00 AM - 6:00 PM",
  /// "8:00 AM – 6:00 PM", "08:00 - 18:00", "24 Hours") to return live open status.
  bool? _computeIsOpenNow(String? hoursText) {
    if (hoursText == null || hoursText.trim().isEmpty) return null;
    final normalized = hoursText.trim().toLowerCase();
    if (normalized.contains('24 hour') ||
        normalized.contains('24/7') ||
        normalized.contains('open 24')) {
      return true;
    }

    final timePattern = RegExp(
      r'(\d{1,2})(?::(\d{2}))?\s*(am|pm)?',
      caseSensitive: false,
    );
    final matches = timePattern.allMatches(normalized).toList();
    if (matches.length < 2) return null;

    int? parseMinutes(RegExpMatch m) {
      final rawHour = int.tryParse(m.group(1) ?? '');
      final rawMin = int.tryParse(m.group(2) ?? '0') ?? 0;
      final meridiem = m.group(3)?.toLowerCase();
      if (rawHour == null || rawMin < 0 || rawMin > 59) return null;

      var hour = rawHour;
      if (meridiem == 'pm' && hour < 12) {
        hour += 12;
      } else if (meridiem == 'am' && hour == 12) {
        hour = 0;
      }
      if (hour < 0 || hour > 23) return null;
      return hour * 60 + rawMin;
    }

    final openMins = parseMinutes(matches[0]);
    final closeMins = parseMinutes(matches[1]);
    if (openMins == null || closeMins == null) return null;

    final now = DateTime.now();
    final nowMins = now.hour * 60 + now.minute;

    if (closeMins >= openMins) {
      return nowMins >= openMins && nowMins <= closeMins;
    }
    // Overnight schedule (e.g., 6:00 PM - 2:00 AM)
    return nowMins >= openMins || nowMins <= closeMins;
  }

  @override
  Widget build(BuildContext context) {
    final hasLogo = _isValidHttpUrl(listing.storeLogoUrl);
    final hoursRaw = listing.operatingHours?.trim();
    final hoursDisplay = (hoursRaw != null && hoursRaw.isNotEmpty)
        ? 'Open Hours: $hoursRaw'
        : 'Open Hours: 8:00 AM – 6:00 PM';
    final openStatus = _computeIsOpenNow(
      (hoursRaw != null && hoursRaw.isNotEmpty) ? hoursRaw : null,
    );

    final avatarBg = isDark ? const Color(0xFF3A1A24) : AppColors.lightPinkBlush;
    final viewBtnBg =
        isDark ? const Color(0xFF2B2735) : AppColors.pureWhite;
    final innerDivider = isDark
        ? const Color(0xFF2B2833)
        : const Color(0xFFE6E6EA);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceTone,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Store Photo / Avatar (52x52 rounded squircle)
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 52,
                  height: 52,
                  color: hasLogo
                      ? (isDark ? const Color(0xFF26232D) : AppColors.pureWhite)
                      : avatarBg,
                  child: hasLogo
                      ? Padding(
                          padding: const EdgeInsets.all(4),
                          child: CachedNetworkImage(
                            imageUrl: listing.storeLogoUrl!.trim(),
                            width: 52,
                            height: 52,
                            fit: BoxFit.contain,
                            errorWidget: (_, __, ___) => Center(
                              child: AppIcon(
                                AppIconGlyph.shopWindow,
                                size: 24,
                                color: accentColor,
                              ),
                            ),
                          ),
                        )
                      : Center(
                          child: AppIcon(
                            AppIconGlyph.shopWindow,
                            size: 24,
                            color: accentColor,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),

              // Store Name & Physical Address
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      listing.storeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: AppIcon(
                            AppIconGlyph.locationPin,
                            size: 13,
                            color: subtleText,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            listing.formattedAddress,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12.5,
                              height: 1.3,
                              fontWeight: FontWeight.w500,
                              color: subtleText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Action Row: Primary "Chat Seller" + Secondary "View Store"
          Row(
            children: [
              Expanded(
                child: Material(
                  color: AppColors.primaryMaroon,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: openingChat ? null : onChatSeller,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (openingChat)
                            const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.pureWhite,
                              ),
                            )
                          else
                            const AppIcon(
                              AppIconGlyph.chat,
                              size: 16,
                              color: AppColors.pureWhite,
                            ),
                          const SizedBox(width: 7),
                          const Flexible(
                            child: Text(
                              'Chat Seller',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.pureWhite,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  color: viewBtnBg,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: onViewStore,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppIcon(
                            AppIconGlyph.shopWindow,
                            size: 16,
                            color: accentColor,
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              'View Store',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: accentColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, thickness: 1, color: innerDivider),
          const SizedBox(height: 10),
          // Operating Hours & Live Open/Closed Status Row (full-width, zero overflow)
          Row(
            children: [
              AppIcon(
                AppIconGlyph.clock,
                size: 14,
                color: subtleText,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  hoursDisplay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: subtleText,
                  ),
                ),
              ),
              if (openStatus != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: openStatus
                        ? (isDark
                            ? const Color(0xFF153123)
                            : AppColors.inStockBg)
                        : (isDark
                            ? const Color(0xFF3A1A20)
                            : AppColors.outOfStockBg),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    openStatus ? 'Open Now' : 'Closed',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: openStatus
                          ? (isDark
                              ? const Color(0xFF6CE5A0)
                              : AppColors.inStockGreen)
                          : (isDark
                              ? const Color(0xFFFF8A9B)
                              : AppColors.outOfStockRed),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ProductImageLightbox extends StatefulWidget {
  final List<String?> images;
  final int initialIndex;
  final String productName;
  final String categoryName;

  const _ProductImageLightbox({
    required this.images,
    required this.initialIndex,
    required this.productName,
    required this.categoryName,
  });

  @override
  State<_ProductImageLightbox> createState() => _ProductImageLightboxState();
}

class _ProductImageLightboxState extends State<_ProductImageLightbox> {
  late final PageController _controller;
  late int _activeIndex;

  @override
  void initState() {
    super.initState();
    _activeIndex = widget.initialIndex.clamp(0, widget.images.length - 1);
    _controller = PageController(initialPage: _activeIndex);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          ScrollConfiguration(
            behavior: _GalleryScrollBehavior(),
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.images.length,
              onPageChanged: (idx) => setState(() => _activeIndex = idx),
              itemBuilder: (context, idx) {
                return Center(
                  child: InteractiveViewer(
                    minScale: 1.0,
                    maxScale: 4.0,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: ProductImageView(
                        imageUrl: widget.images[idx],
                        productName: widget.productName,
                        categoryName: widget.categoryName,
                        fit: BoxFit.contain,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  _FloatingIconButton(
                    icon: AppIconGlyph.close,
                    tooltip: 'Close preview',
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    iconColor: AppColors.pureWhite,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  if (widget.images.length > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_activeIndex + 1} / ${widget.images.length}',
                        style: const TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.pureWhite,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GalleryScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
      };
}
