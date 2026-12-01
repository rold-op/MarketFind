import 'package:material_ui/material_ui.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static const String fontFamily = 'Geist';

  static const TextStyle tabularPriceStyle = TextStyle(
    fontFamily: fontFamily,
    fontFeatures: [FontFeature.tabularFigures()],
    fontWeight: FontWeight.w700,
    color: AppColors.primaryMaroon,
  );

  static ThemeData get lightTheme {
    final baseText = ThemeData.light().textTheme.apply(
          fontFamily: fontFamily,
          bodyColor: AppColors.darkNavy,
          displayColor: AppColors.darkNavy,
        );

    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primaryMaroon,
      primary: AppColors.primaryMaroon,
      secondary: AppColors.darkNavy,
      tertiary: AppColors.lightPinkBlush,
      surface: AppColors.pureWhite,
      onSurface: AppColors.darkNavy,
      outline: AppColors.lightGrey,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.pureWhite,
      dividerColor: AppColors.lightGrey,
      textTheme: baseText.copyWith(
        headlineMedium: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.48,
          color: AppColors.darkNavy,
        ),
        titleLarge: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.32,
          color: AppColors.darkNavy,
        ),
        titleMedium: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AppColors.darkNavy,
        ),
        bodyLarge: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          height: 1.45,
          color: AppColors.darkNavy,
        ),
        bodyMedium: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          height: 1.4,
          color: AppColors.darkNavy,
        ),
        bodySmall: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 12,
          color: AppColors.mutedSlate,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.pureWhite,
        foregroundColor: AppColors.darkNavy,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: AppColors.darkNavy,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.softSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.inkBlack,
          foregroundColor: AppColors.pureWhite,
          elevation: 0,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.inkBlack,
          side: const BorderSide(color: AppColors.hairlineBorder, width: 1.2),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.mutedSlate,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.pureWhite,
        surfaceTintColor: Colors.transparent,
        constraints: BoxConstraints(maxWidth: 540),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.pureWhite,
        surfaceTintColor: Colors.transparent,
        constraints: BoxConstraints(maxWidth: 520),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.inkBlack,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        contentTextStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.15,
          color: AppColors.pureWhite,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.softSurface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide:
              const BorderSide(color: AppColors.inkBlack, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide:
              const BorderSide(color: AppColors.outOfStockRed, width: 1.4),
        ),
      ),
    );
  }
}
