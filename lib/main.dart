import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'config/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'l10n/custom_material_localizations.dart';
import 'l10n/locale_controller.dart';
import 'providers/app_providers.dart';
import 'routing/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final initialLocale = await LocaleController.readPersistedLocale();

  try {
    await SupabaseConfig.initialize();
  } catch (e, stackTrace) {
    debugPrint('Supabase initialization failed: $e\n$stackTrace');
  }

  runApp(
    ProviderScope(
      overrides: [
        initialLocaleProvider.overrideWithValue(initialLocale),
      ],
      child: const MarketFindApp(),
    ),
  );
}

ThemeData _buildDarkTheme() {
  const darkColorScheme = ColorScheme.dark(
    primary: Color(0xFFE05A78), // Soft rose-maroon for icons/focus
    onPrimary: Colors.white,
    primaryContainer: Color(0xFF3A1A24), // Muted maroon tint for chips/badges
    onPrimaryContainer: Color(0xFFFFD9E0),
    secondary: Color(0xFFF093A8),
    surface: Color(0xFF1C1A21), // Elevated card surface
    onSurface: Color(0xFFF4F1F6), // Warm off-white text
    surfaceContainerHighest: Color(0xFF26232D),
    outline: Color(0xFF342F3D), // Subtle borders/dividers
    error: Color(0xFFFB7185),
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: AppTheme.fontFamily,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF111014), // Deep warm obsidian
    colorScheme: darkColorScheme,
    cardColor: const Color(0xFF1C1A21),
    dividerColor: const Color(0xFF2E2A36),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF111014),
      foregroundColor: Color(0xFFF4F1F6),
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Color(0xFF1C1A21),
      surfaceTintColor: Colors.transparent,
      constraints: BoxConstraints(maxWidth: 540),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: Color(0xFF1C1A21),
      surfaceTintColor: Colors.transparent,
      constraints: BoxConstraints(maxWidth: 520),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF26232D),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFF3B3547), width: 1),
      ),
      contentTextStyle: const TextStyle(
        fontFamily: AppTheme.fontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        color: Color(0xFFF4F1F6),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF26232D),
      labelStyle: const TextStyle(color: Color(0xFFA8A2B3)),
      hintStyle: const TextStyle(color: Color(0xFF7A7485)),
      prefixIconColor: const Color(0xFFE05A78),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF342F3D)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF342F3D)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE05A78), width: 1.8),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFA82443), // Rich maroon button
        foregroundColor: Colors.white,
        elevation: 0,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF1C1A21),
      indicatorColor: const Color(0xFF3A1A24),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: Color(0xFFFFB3C1));
        }
        return const IconThemeData(color: Color(0xFFA8A2B3));
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(
            color: Color(0xFFFFB3C1),
            fontWeight: FontWeight.w700,
            fontSize: 12,
          );
        }
        return const TextStyle(color: Color(0xFFA8A2B3), fontSize: 12);
      }),
    ),
  );
}

class MarketFindApp extends ConsumerWidget {
  const MarketFindApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final currentLocale = ref.watch(localeControllerProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'MARKETFind',
      locale: currentLocale,
      supportedLocales: const [
        Locale('en'),
        Locale('fil'),
        Locale('ceb'),
        Locale('mrw'),
      ],
      localizationsDelegates: const [
        CustomMaterialLocalizationsDelegate(),
        CustomCupertinoLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: themeMode,
      theme: AppTheme.lightTheme,
      darkTheme: _buildDarkTheme(),
      routerConfig: router,
    );
  }
}
