import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:marketfind/l10n/app_strings.dart';
import 'package:marketfind/l10n/custom_material_localizations.dart';
import 'package:marketfind/l10n/locale_controller.dart';
import 'package:marketfind/util/formatters.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
      'LocaleController persists app_locale and resolves all 4 languages with en fallback',
      () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(localeControllerProvider.notifier);

    // Default English
    expect(notifier.currentLocale, const Locale('en'));
    expect(notifier.tr('app_language'), 'Language');
    expect(notifier.tr('home'), 'Home');

    // Filipino (fil)
    await notifier.setLocale('fil');
    expect(notifier.currentLocale, const Locale('fil'));
    expect(notifier.tr('app_language'), 'Wika');
    expect(notifier.tr('home'), 'Tahanan');
    expect(notifier.tr('search'), 'Maghanap');
    expect(notifier.tr('settings'), 'Mga Setting');
    expect(notifier.tr('login'), 'Mag-log In');
    expect(notifier.tr('logout'), 'Mag-log Out');
    expect(notifier.tr('save'), 'I-save');
    expect(notifier.tr('cancel'), 'Kanselahin');
    expect(notifier.tr('confirm'), 'Kumpirmahin');
    expect(notifier.tr('loading'), 'Naglo-load...');
    expect(notifier.tr('error_generic'), 'May nangyaring mali');

    // Cebuano (ceb)
    await notifier.setLocale('ceb');
    expect(notifier.currentLocale, const Locale('ceb'));
    expect(notifier.tr('app_language'), 'Pinulongan');
    expect(notifier.tr('home'), 'Balay / Home');
    expect(notifier.tr('search'), 'Pangita');
    expect(notifier.tr('settings'), 'Mga Setting');
    expect(notifier.tr('login'), 'Sulod');
    expect(notifier.tr('logout'), 'Gawas');
    expect(notifier.tr('save'), 'Tipigi');
    expect(notifier.tr('cancel'), 'Kanselahon');
    expect(notifier.tr('confirm'), 'Kumpirmahon');
    expect(notifier.tr('loading'), 'Nag-load...');
    expect(notifier.tr('error_generic'), 'Adunay nahitabong sayop');

    // Maranao (mrw)
    await notifier.setLocale('mrw');
    expect(notifier.currentLocale, const Locale('mrw'));
    expect(notifier.tr('app_language'), 'Basa');
    expect(notifier.tr('home'), 'Walay');
    expect(notifier.tr('search'), 'Mbanog');
    expect(notifier.tr('profile'), 'Profil');
    expect(notifier.tr('settings'), 'Atoran');
    expect(notifier.tr('login'), 'Sold');
    expect(notifier.tr('logout'), 'Liyo');
    expect(notifier.tr('save'), 'Simpan');
    expect(notifier.tr('cancel'), 'Batal');
    expect(notifier.tr('confirm'), 'Tangkëd');
    expect(notifier.tr('loading'), 'Pënggola...');
    expect(notifier.tr('error_generic'), 'Adën a miyasagad a ribat');

    // Persisted under app_locale
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(LocaleController.storageKey), 'mrw');
    expect(await LocaleController.readPersistedLocale(), const Locale('mrw'));

    // Unknown code normalizes to English fallback
    await notifier.setLocale('xx');
    expect(notifier.currentLocale, const Locale('en'));
  });

  testWidgets(
      'MaterialApp switches across en, fil, ceb, mrw cleanly with PHP currency',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) {
            final locale = ref.watch(localeControllerProvider);
            return MaterialApp(
              locale: locale,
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
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Column(
                    children: [
                      Text(AppStrings.of(ctx).home),
                      Text(AppStrings.of(ctx).appLanguage),
                      Text(Formatters.formatPhp(1250.5)),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final notifier = container.read(localeControllerProvider.notifier);

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('₱1,250.50'), findsOneWidget);

    await notifier.setLocale('fil');
    await tester.pumpAndSettle();
    expect(find.text('Tahanan'), findsOneWidget);
    expect(find.text('Wika'), findsOneWidget);
    expect(find.text('₱1,250.50'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await notifier.setLocale('ceb');
    await tester.pumpAndSettle();
    expect(find.text('Balay / Home'), findsOneWidget);
    expect(find.text('Pinulongan'), findsOneWidget);
    expect(find.text('₱1,250.50'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await notifier.setLocale('mrw');
    await tester.pumpAndSettle();
    expect(find.text('Walay'), findsOneWidget);
    expect(find.text('Basa'), findsOneWidget);
    expect(find.text('₱1,250.50'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
