import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import '../core/theme/app_colors.dart';
import 'app_icon.dart';

class ProductImageView extends StatelessWidget {
  final String? imageUrl;
  final String productName;
  final String? categoryName;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final BoxFit fit;

  const ProductImageView({
    super.key,
    required this.imageUrl,
    required this.productName,
    this.categoryName,
    this.width,
    this.height,
    this.borderRadius,
    this.fit = BoxFit.contain,
  });

  bool _isValidHttpUrl(String? raw) {
    if (raw == null) return false;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    return (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  String get _resolvedFallbackUrl {
    final text =
        '${productName.toLowerCase()} ${(categoryName ?? '').toLowerCase()}';

    if (text.contains('laptop') ||
        text.contains('macbook') ||
        text.contains('notebook pc')) {
      return 'https://images.unsplash.com/photo-1496181133206-80ce9b88a853?auto=format&fit=crop&w=600&q=80';
    }
    if (text.contains('phone') ||
        text.contains('iphone') ||
        text.contains('samsung') ||
        text.contains('charger') ||
        text.contains('earphone') ||
        text.contains('powerbank')) {
      return 'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?auto=format&fit=crop&w=600&q=80';
    }
    if (text.contains('calculator') ||
        text.contains('casio') ||
        text.contains('scientific')) {
      return 'https://images.unsplash.com/photo-1587145820266-a5951ee6f620?auto=format&fit=crop&w=600&q=80';
    }
    if (text.contains('pen') ||
        text.contains('notebook') ||
        text.contains('paper') ||
        text.contains('school') ||
        text.contains('bond')) {
      return 'https://images.unsplash.com/photo-1456735190827-d1262f71b8a3?auto=format&fit=crop&w=600&q=80';
    }
    if (text.contains('rice') ||
        text.contains('coffee') ||
        text.contains('noodle') ||
        text.contains('food') ||
        text.contains('grocery') ||
        text.contains('water')) {
      return 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=600&q=80';
    }
    if (text.contains('fan') ||
        text.contains('lamp') ||
        text.contains('kettle') ||
        text.contains('dorm') ||
        text.contains('appliance')) {
      return 'https://images.unsplash.com/photo-1513694203232-719a280e022f?auto=format&fit=crop&w=600&q=80';
    }
    if (text.contains('cloth') ||
        text.contains('boutique') ||
        text.contains('botique') ||
        text.contains('shirt') ||
        text.contains('dress') ||
        text.contains('abaya') ||
        text.contains('hijab') ||
        text.contains('apparel') ||
        text.contains('fashion')) {
      return 'https://images.unsplash.com/photo-1489987707025-afc232f7ea0f?auto=format&fit=crop&w=600&q=80';
    }
    if (text.contains('bag') || text.contains('backpack')) {
      return 'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&w=600&q=80';
    }
    return 'https://images.unsplash.com/photo-1523275335684-37898b6baf30?auto=format&fit=crop&w=600&q=80';
  }

  AppIconGlyph get _categoryIcon {
    final text =
        '${productName.toLowerCase()} ${(categoryName ?? '').toLowerCase()}';
    if (text.contains('laptop') ||
        text.contains('phone') ||
        text.contains('electronic')) {
      return AppIconGlyph.laptop;
    }
    if (text.contains('school') ||
        text.contains('pen') ||
        text.contains('calculator')) {
      return AppIconGlyph.editNote;
    }
    if (text.contains('food') ||
        text.contains('grocery') ||
        text.contains('rice')) {
      return AppIconGlyph.cart;
    }
    if (text.contains('cloth') ||
        text.contains('boutique') ||
        text.contains('botique') ||
        text.contains('shirt') ||
        text.contains('dress') ||
        text.contains('abaya') ||
        text.contains('hijab') ||
        text.contains('apparel') ||
        text.contains('fashion')) {
      return AppIconGlyph.shirt;
    }
    return AppIconGlyph.shoppingBag;
  }

  int? _cacheDimension(double? logicalSize, double dpr) {
    if (logicalSize == null || !logicalSize.isFinite || logicalSize <= 0) {
      return null;
    }
    return (logicalSize * dpr).round().clamp(32, 1600);
  }

  Widget _iconPlaceholder(BuildContext context, {required bool isError}) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final memW = _cacheDimension(width, dpr);

    if (isError && _isValidHttpUrl(imageUrl)) {
      return CachedNetworkImage(
        imageUrl: _resolvedFallbackUrl,
        width: width,
        height: height,
        fit: fit,
        memCacheWidth: memW,
        placeholder: (_, __) => _iconBox(isError: true),
        errorWidget: (_, __, ___) => _iconBox(isError: true),
      );
    }

    return _iconBox(isError: isError);
  }

  Widget _iconBox({required bool isError}) {
    return Container(
      width: width,
      height: height,
      color: isError
          ? AppColors.lightPinkBlush
          : AppColors.lightPinkBlush.withValues(alpha: 0.55),
      alignment: Alignment.center,
      child: AppIcon(
        _categoryIcon,
        color: isError
            ? AppColors.primaryMaroon
            : AppColors.primaryMaroon.withValues(alpha: 0.45),
        size: 28,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasCustomUrl = _isValidHttpUrl(imageUrl);
    final effectiveUrl = hasCustomUrl ? imageUrl!.trim() : _resolvedFallbackUrl;
    final radius = borderRadius ?? BorderRadius.circular(14);
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final stageBg = isDark ? const Color(0xFF26232D) : AppColors.pureWhite;

    return Semantics(
      label: productName,
      image: true,
      child: ClipRRect(
        borderRadius: radius,
        child: Container(
          width: width,
          height: height,
          color: fit == BoxFit.contain ? stageBg : null,
          padding: fit == BoxFit.contain ? const EdgeInsets.all(6) : null,
          alignment: Alignment.center,
          child: CachedNetworkImage(
            imageUrl: effectiveUrl,
            width: width,
            height: height,
            fit: fit,
            memCacheWidth: _cacheDimension(width, dpr),
            placeholder: (ctx, __) => _iconPlaceholder(ctx, isError: false),
            errorWidget: (ctx, __, ___) => _iconPlaceholder(ctx, isError: true),
          ),
        ),
      ),
    );
  }
}
