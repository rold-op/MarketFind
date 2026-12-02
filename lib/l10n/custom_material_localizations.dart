import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Unified custom Material localization delegate for regional locales (`ceb`, `mrw`)
/// not included in Flutter's [GlobalMaterialLocalizations].
///
/// Falls back cleanly to [DefaultMaterialLocalizations] (English) for system-level
/// widgets (dialogs, date/time pickers, semantics) without runtime locale warnings.
class CustomMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  static const List<String> _customLanguageCodes = ['ceb', 'mrw'];

  const CustomMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      _customLanguageCodes.contains(locale.languageCode);

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture<MaterialLocalizations>(
        const DefaultMaterialLocalizations(),
      );

  @override
  bool shouldReload(CustomMaterialLocalizationsDelegate old) => false;
}

/// Unified custom Cupertino localization delegate for regional locales (`ceb`, `mrw`).
///
/// Falls back cleanly to [DefaultCupertinoLocalizations] (English) for Cupertino
/// widgets and text selection controls without runtime locale warnings.
class CustomCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  static const List<String> _customLanguageCodes = ['ceb', 'mrw'];

  const CustomCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      _customLanguageCodes.contains(locale.languageCode);

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      SynchronousFuture<CupertinoLocalizations>(
        const DefaultCupertinoLocalizations(),
      );

  @override
  bool shouldReload(CustomCupertinoLocalizationsDelegate old) => false;
}
