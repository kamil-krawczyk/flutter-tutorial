import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:jezyki_i_motywy/wspolne/wybor_jezyka.dart';
import 'package:material_ui/material_ui.dart';

/// Skrót: wynik domyślnego algorytmu Fluttera.
Locale wynik(List<Locale>? uzytkownik, List<Locale> aplikacja) =>
    basicLocaleListResolution(uzytkownik, aplikacja);

void main() {
  const en = Locale('en');
  const pl = Locale('pl');
  const enPl = [en, pl];

  group('basicLocaleListResolution z językami aplikacji en, pl', () {
    test('pl_PL: zgodny sam język, region przepada', () {
      expect(wynik([const Locale('pl', 'PL')], enPl), pl);
    });
    test('en_GB: zgodny sam język, region przepada', () {
      expect(wynik([const Locale('en', 'GB')], enPl), en);
    });
    test('de: nic nie pasuje, pierwszy z listy aplikacji', () {
      expect(wynik([const Locale('de')], enPl), en);
    });
    test('de, pl: następny język użytkownika', () {
      expect(wynik([const Locale('de'), pl], enPl), pl);
    });
    test(
      'pl_PL, en: dopasowanie samego języka na pierwszym miejscu wygrywa',
      () {
        expect(wynik([const Locale('pl', 'PL'), en], enPl), pl);
      },
    );
    test('fr, pl_PL, en: dokładne en wygrywa z pl dopasowanym po języku', () {
      expect(
        wynik([const Locale('fr'), const Locale('pl', 'PL'), en], enPl),
        en,
      );
    });
    test('fr, pl_PL, en_US: tym razem pl', () {
      expect(
        wynik([
          const Locale('fr'),
          const Locale('pl', 'PL'),
          const Locale('en', 'US'),
        ], enPl),
        pl,
      );
    });
    test('Linux z LANG=pl_PL.UTF-8: pl_PL, pl, C', () {
      expect(
        wynik([const Locale('pl', 'PL'), pl, const Locale('C')], enPl),
        pl,
      );
    });
    test('Mac z regionem Polska: en_PL, pl_PL', () {
      expect(
        wynik([const Locale('en', 'PL'), const Locale('pl', 'PL')], enPl),
        en,
      );
    });
    test('pusta lista albo null: pierwszy z listy aplikacji', () {
      expect(wynik([], enPl), en);
      expect(wynik(null, enPl), en);
    });
  });

  group('basicLocaleListResolution: regiony i skrypty', () {
    test('dokładne dopasowanie zwraca język użytkownika', () {
      const aplikacja = [en, Locale('en', 'GB')];
      expect(
        wynik([const Locale('en', 'GB')], aplikacja),
        const Locale('en', 'GB'),
      );
      expect(wynik([const Locale('en', 'AU')], aplikacja), en);
    });
    test('zh: skrypt wygrywa z samym językiem', () {
      const hant = Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant');
      const aplikacja = [en, Locale('zh'), hant];
      const hantTw = Locale.fromSubtags(
        languageCode: 'zh',
        scriptCode: 'Hant',
        countryCode: 'TW',
      );
      expect(wynik([hantTw], aplikacja), hant);
      // Bez skryptu (tak podaje go Linux) Tajwan dostaje chiński uproszczony.
      expect(wynik([const Locale('zh', 'TW')], aplikacja), const Locale('zh'));
    });
    test('sam region, gdy język nie pasuje', () {
      const aplikacja = [Locale('en', 'US'), Locale('pl', 'PL')];
      expect(
        wynik([const Locale('uk', 'PL')], aplikacja),
        const Locale('pl', 'PL'),
      );
      expect(
        wynik([const Locale('uk', 'UA')], aplikacja),
        const Locale('en', 'US'),
      );
    });
  });

  group('gen-l10n', () {
    test('preferred-supported-locales: [en] stawia en na początku', () {
      // Od modułu 1.5: arabski za angielskim, nie na początku.
      expect(AppLocalizations.supportedLocales, [en, const Locale('ar'), pl]);
    });
    test('Locale("en_GB") to język o kodzie en_GB, nie en z regionem GB', () {
      expect(const Locale('en_GB').languageCode, 'en_GB');
      expect(const Locale('en_GB').countryCode, isNull);
      expect(const Locale('en_GB').toLanguageTag(), 'en_GB');
    });
  });

  group('MaterialApp z callbackiem i bez', () {
    /// Wybrany język i krótka data 24.12.2026 dla listy języków [jezyki].
    Future<(Locale, String)> sprawdz(
      WidgetTester tester,
      List<Locale> jezyki, {
      LocaleListResolutionCallback? callback,
      Locale? wymuszony,
    }) async {
      tester.platformDispatcher.localesTestValue = jezyki;
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      late Locale wybrany;
      late String data;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          localeListResolutionCallback: callback,
          locale: wymuszony,
          home: Builder(
            builder: (context) {
              wybrany = Localizations.localeOf(context);
              data = MaterialLocalizations.of(context)
                  .formatCompactDate(DateTime(2026, 12, 24));
              return const SizedBox();
            },
          ),
        ),
      );
      return (wybrany, data);
    }

    testWidgets('en_GB bez callbacku: en i data po amerykańsku', (
      tester,
    ) async {
      expect(await sprawdz(tester, [const Locale('en', 'GB')]), (
        en,
        '12/24/2026',
      ));
    });
    testWidgets('en_GB z wybierzJezyk: en_GB i data po brytyjsku', (
      tester,
    ) async {
      expect(
        await sprawdz(tester, [
          const Locale('en', 'GB'),
        ], callback: wybierzJezyk),
        (const Locale('en', 'GB'), '24/12/2026'),
      );
    });
    testWidgets('en_PL z wybierzJezyk: en_PL, data jak dla en', (tester) async {
      expect(
        await sprawdz(tester, [
          const Locale('en', 'PL'),
          const Locale('pl', 'PL'),
        ], callback: wybierzJezyk),
        (const Locale('en', 'PL'), '12/24/2026'),
      );
    });
    testWidgets('callback zwraca null: decyduje algorytm Fluttera', (
      tester,
    ) async {
      expect(
        await sprawdz(tester, [
          const Locale('de'),
        ], callback: (jezyki, obslugiwane) => null),
        (en, '12/24/2026'),
      );
    });

    testWidgets('wymuszone Locale("en_GB"): język zapasowy en', (tester) async {
      expect(
        await sprawdz(
          tester,
          [const Locale('en', 'GB')],
          callback: wybierzJezyk,
          wymuszony: const Locale('en_GB'),
        ),
        (en, '12/24/2026'),
      );
    });
  });

  group('wybierzJezyk', () {
    test('zachowuje region', () {
      expect(
        wybierzJezyk([const Locale('en', 'GB')], enPl),
        const Locale('en', 'GB'),
      );
    });
    test('pierwszy znany język w kolejności użytkownika', () {
      expect(
        wybierzJezyk([const Locale('fr'), const Locale('pl', 'PL'), en], enPl),
        const Locale('pl', 'PL'),
      );
    });
    test('nic nie pasuje: null, czyli algorytm Fluttera', () {
      expect(
        wybierzJezyk([const Locale('de'), const Locale('C')], enPl),
        isNull,
      );
      expect(wybierzJezyk(null, enPl), isNull);
      expect(wybierzJezyk([const Locale('en_GB')], enPl), isNull);
    });
  });
}
