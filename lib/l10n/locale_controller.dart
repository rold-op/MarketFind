import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_strings.dart';

/// Persisted reactive locale controller backed by [SharedPreferences].
///
/// Stores the selected language under key `'app_locale'` with accepted values:
/// `'en'` (default), `'fil'` (Filipino), `'ceb'` (Cebuano), `'mrw'` (Maranao).
class LocaleController extends StateNotifier<Locale> {
  static const String storageKey = 'app_locale';
  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('fil'),
    Locale('ceb'),
    Locale('mrw'),
  ];

  LocaleController([Locale initialLocale = const Locale('en')])
      : super(Locale(AppStrings.normalizeCode(initialLocale.languageCode)));

  Locale get currentLocale => state;

  /// Translates [key] using the active locale, falling back to English (`en`)
  /// if a key is missing in the active language.
  String tr(String key) => AppStrings.tr(state.languageCode, key);

  /// Reads the persisted locale code from [SharedPreferences].
  static Future<Locale> readPersistedLocale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(storageKey);
      return Locale(AppStrings.normalizeCode(saved));
    } catch (_) {
      return const Locale('en');
    }
  }

  /// Hydrates state from [SharedPreferences] after controller construction.
  Future<void> loadSavedLocale() async {
    final savedLocale = await readPersistedLocale();
    if (mounted && savedLocale != state) {
      state = savedLocale;
    }
  }

  /// Updates the active UI locale immediately and persists it to local storage.
  Future<void> setLocale(String languageCode) async {
    final normalized = AppStrings.normalizeCode(languageCode);
    final nextLocale = Locale(normalized);

    if (state != nextLocale) {
      state = nextLocale;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, normalized);
    } catch (_) {
      // Keep the in-memory locale active even if storage write fails.
    }
  }
}

/// Optional boot-time initial locale override populated before `runApp()`.
final initialLocaleProvider = Provider<Locale>((ref) => const Locale('en'));

/// Reactive Riverpod provider for the active app [Locale].
final localeControllerProvider =
    StateNotifierProvider<LocaleController, Locale>((ref) {
  final initialLocale = ref.watch(initialLocaleProvider);
  return LocaleController(initialLocale);
});

/// Convenience provider exposing [AppStrings] for the active [Locale].
final appStringsProvider = Provider<AppStrings>((ref) {
  final locale = ref.watch(localeControllerProvider);
  return AppStrings.forCode(locale.languageCode);
});
