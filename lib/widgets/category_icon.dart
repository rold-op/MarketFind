import 'package:material_ui/material_ui.dart';
import '../core/theme/app_colors.dart';
import '../models/category_model.dart';
import 'app_icon.dart';

/// Semantic glyph families for MARKETFind product categories.
enum CategoryIconKind {
  schoolOffice,
  groceries,
  dormEssentials,
  snacksDrinks,
  electronics,
  mobileAccessories,
  hardwareRepairs,
  hardwareSupplies,
  pharmacy,
  beautyCare,
  fashion,
  homeLiving,
  printingServices,
  sportsFitness,
  booksMedia,
  general,
}

/// Iconoir-powered category icon widget with uniform stroke weight.
class CategoryIcon extends StatelessWidget {
  final CategoryIconKind kind;
  final double size;
  final Color? color;

  const CategoryIcon({
    super.key,
    required this.kind,
    this.size = 24,
    this.color,
  });

  /// Resolves the best matching [CategoryIconKind] from category metadata.
  static CategoryIconKind resolveKind({
    required String name,
    String? slug,
    String? iconName,
  }) {
    final text = '$name ${slug ?? ''} ${iconName ?? ''}'.toLowerCase();

    if (_hasAny(text, const ['general', 'merchandise', 'misc', 'all'])) {
      return CategoryIconKind.general;
    }
    if (_hasAny(text, const [
      'personal',
      'care',
      'beauty',
      'skin',
      'cosmetic',
      'hygiene',
      'toilet',
      'soap',
    ])) {
      return CategoryIconKind.beautyCare;
    }
    if (_hasAny(text, const [
      'pharmac',
      'health',
      'med',
      'clinic',
      'wellness',
      'vitamin',
    ])) {
      return CategoryIconKind.pharmacy;
    }
    if (_hasAny(text, const ['hardware', 'tool', 'repair', 'construct', 'diy', 'build'])) {
      if (_hasAny(text, const ['repair', 'fix', 'handyman', 'mainten'])) {
        return CategoryIconKind.hardwareRepairs;
      }
      return CategoryIconKind.hardwareSupplies;
    }
    if (_hasAny(text, const [
      'snack',
      'drink',
      'beverag',
      'coffee',
      'cafe',
      'bakery',
      'refresh',
      'tea',
    ])) {
      return CategoryIconKind.snacksDrinks;
    }
    if (_hasAny(text, const ['grocer', 'pantry', 'food', 'market', 'produce', 'fresh', 'rice'])) {
      if (_hasAny(text, const ['dorm', 'essential', 'household', 'daily'])) {
        return CategoryIconKind.dormEssentials;
      }
      return CategoryIconKind.groceries;
    }
    if (_hasAny(text, const [
      'accessor',
      'audio',
      'headphone',
      'earphone',
      'charger',
      'cable',
      'powerbank',
      'phone',
      'mobile',
    ])) {
      return CategoryIconKind.mobileAccessories;
    }
    if (_hasAny(text, const [
      'electronic',
      'gadget',
      'tech',
      'laptop',
      'computer',
      'device',
      'pc',
    ])) {
      return CategoryIconKind.electronics;
    }
    if (_hasAny(text, const [
      'print',
      'copy',
      'photocopy',
      'service',
      'laundry',
    ])) {
      return CategoryIconKind.printingServices;
    }
    if (_hasAny(text, const [
      'school',
      'office',
      'stationer',
      'suppl',
      'pen',
      'paper',
      'notebook',
    ])) {
      return CategoryIconKind.schoolOffice;
    }
    if (_hasAny(text, const ['book', 'textbook', 'novel', 'read', 'media'])) {
      return CategoryIconKind.booksMedia;
    }
    if (_hasAny(text, const [
      'cloth',
      'boutique',
      'botique',
      'fashion',
      'apparel',
      'wear',
      'uniform',
      'shoe',
      'bag',
      'garment',
      'hijab',
      'abaya',
      'dress',
    ])) {
      return CategoryIconKind.fashion;
    }
    if (_hasAny(text, const [
      'home',
      'living',
      'dorm',
      'furniture',
      'appliance',
      'kitchen',
      'bedding',
    ])) {
      return CategoryIconKind.homeLiving;
    }
    if (_hasAny(text, const [
      'sport',
      'fit',
      'gym',
      'outdoor',
      'athlet',
      'active',
    ])) {
      return CategoryIconKind.sportsFitness;
    }
    return CategoryIconKind.general;
  }

  /// Resolves a list of categories while guaranteeing zero duplicate icons
  /// across the strip (even if two categories share a broad keyword).
  static List<CategoryIconKind> resolveUniqueKinds(
    List<CategoryModel> categories,
  ) {
    final used = <CategoryIconKind>{};
    final result = <CategoryIconKind>[];

    for (final cat in categories) {
      final preferred = resolveKind(
        name: cat.name,
        slug: cat.slug,
        iconName: cat.iconName,
      );

      CategoryIconKind chosen = preferred;
      if (used.contains(chosen)) {
        final candidates = _fallbacksFor(preferred);
        final nextUnused = candidates.firstWhere(
          (k) => !used.contains(k),
          orElse: () => CategoryIconKind.values.firstWhere(
            (k) => !used.contains(k),
            orElse: () => preferred,
          ),
        );
        chosen = nextUnused;
      }

      used.add(chosen);
      result.add(chosen);
    }

    return result;
  }

  static List<CategoryIconKind> _fallbacksFor(CategoryIconKind primary) {
    return switch (primary) {
      CategoryIconKind.groceries => const [
          CategoryIconKind.dormEssentials,
          CategoryIconKind.snacksDrinks,
          CategoryIconKind.homeLiving,
        ],
      CategoryIconKind.dormEssentials => const [
          CategoryIconKind.groceries,
          CategoryIconKind.homeLiving,
          CategoryIconKind.snacksDrinks,
        ],
      CategoryIconKind.electronics => const [
          CategoryIconKind.mobileAccessories,
          CategoryIconKind.printingServices,
        ],
      CategoryIconKind.mobileAccessories => const [
          CategoryIconKind.electronics,
          CategoryIconKind.printingServices,
        ],
      CategoryIconKind.hardwareRepairs => const [
          CategoryIconKind.hardwareSupplies,
          CategoryIconKind.homeLiving,
        ],
      CategoryIconKind.hardwareSupplies => const [
          CategoryIconKind.hardwareRepairs,
          CategoryIconKind.homeLiving,
        ],
      CategoryIconKind.pharmacy => const [
          CategoryIconKind.beautyCare,
          CategoryIconKind.sportsFitness,
        ],
      CategoryIconKind.beautyCare => const [
          CategoryIconKind.pharmacy,
          CategoryIconKind.fashion,
        ],
      CategoryIconKind.schoolOffice => const [
          CategoryIconKind.booksMedia,
          CategoryIconKind.printingServices,
        ],
      _ => CategoryIconKind.values,
    };
  }

  static bool _hasAny(String haystack, List<String> needles) {
    for (final needle in needles) {
      if (haystack.contains(needle)) return true;
    }
    return false;
  }

  AppIconGlyph get _glyph => switch (kind) {
        CategoryIconKind.schoolOffice => AppIconGlyph.openBook,
        CategoryIconKind.groceries => AppIconGlyph.cart,
        CategoryIconKind.dormEssentials => AppIconGlyph.shoppingBag,
        CategoryIconKind.snacksDrinks => AppIconGlyph.coffeeCup,
        CategoryIconKind.electronics => AppIconGlyph.laptop,
        CategoryIconKind.mobileAccessories => AppIconGlyph.headset,
        CategoryIconKind.hardwareRepairs => AppIconGlyph.wrench,
        CategoryIconKind.hardwareSupplies => AppIconGlyph.hammer,
        CategoryIconKind.pharmacy => AppIconGlyph.pharmacy,
        CategoryIconKind.beautyCare => AppIconGlyph.soap,
        CategoryIconKind.fashion => AppIconGlyph.shirt,
        CategoryIconKind.homeLiving => AppIconGlyph.lamp,
        CategoryIconKind.printingServices => AppIconGlyph.printer,
        CategoryIconKind.sportsFitness => AppIconGlyph.gym,
        CategoryIconKind.booksMedia => AppIconGlyph.bookStack,
        CategoryIconKind.general => AppIconGlyph.category,
      };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedColor = color ??
        (isDark ? const Color(0xFFFFB3C1) : AppColors.primaryMaroon);

    return AppIcon(
      _glyph,
      size: size,
      color: resolvedColor,
    );
  }
}
