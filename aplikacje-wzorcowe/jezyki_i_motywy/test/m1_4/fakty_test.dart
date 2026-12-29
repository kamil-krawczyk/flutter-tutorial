import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:jezyki_i_motywy/m1_4/jezyk.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

import 'pomocnicze.dart';

/// Liczniki wywołań build w teście „co się przebudowuje”.
final budowania = <String, int>{};

class _ZTekstem extends StatelessWidget {
  const _ZTekstem();

  @override
  Widget build(BuildContext context) {
    budowania.update('z tekstem', (n) => n + 1, ifAbsent: () => 1);
    return Text(context.l10n.tytulAplikacji);
  }
}

class _BezTekstu extends StatelessWidget {
  const _BezTekstu();

  @override
  Widget build(BuildContext context) {
    budowania.update('bez tekstu', (n) => n + 1, ifAbsent: () => 1);
    return const SizedBox(height: 10);
  }
}

class _Ekran extends StatelessWidget {
  const _Ekran();

  @override
  Widget build(BuildContext context) {
    budowania.update('ekran', (n) => n + 1, ifAbsent: () => 1);
    return const Column(children: [_ZTekstem(), _BezTekstu()]);
  }
}

/// Zasoby, które wczytują się asynchronicznie (np. z sieci albo pliku).
class _Wolne {
  const _Wolne(this.jezyk);
  final String jezyk;
}

class _WolnyDelegat extends LocalizationsDelegate<_Wolne> {
  const _WolnyDelegat();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<_Wolne> load(Locale locale) => Future.delayed(
    const Duration(milliseconds: 100),
    () => _Wolne(locale.languageCode),
  );

  @override
  bool shouldReload(_WolnyDelegat old) => false;
}

ProviderContainer kontener(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

void main() {
  tearDown(() => Intl.defaultLocale = null);

  testWidgets('przebudowują się tylko widgety zależne od Localizations', (
    tester,
  ) async {
    budowania.clear();
    await uruchom(tester, [
      const Locale('pl'),
    ], ekran: const Scaffold(body: _Ekran()));
    expect(budowania, {'ekran': 1, 'z tekstem': 1, 'bez tekstu': 1});

    await kontener(tester).read(wybranyJezykProvider.notifier).ustaw('en');
    await tester.pump();
    expect(find.text('Languages and themes'), findsOneWidget);
    expect(budowania, {'ekran': 1, 'z tekstem': 2, 'bez tekstu': 1});
  });

  testWidgets('nowy język jest widoczny w następnej klatce', (tester) async {
    await uruchom(tester, [const Locale('pl')]);
    await tester.tap(find.text('English'));
    await tester.pump();
    expect(find.text('App language'), findsOneWidget);
  });

  testWidgets('delegat asynchroniczny: stary język do końca wczytywania', (
    tester,
  ) async {
    final jezyk = ValueNotifier(const Locale('pl'));
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: jezyk,
        builder: (context, wartosc, _) => MaterialApp(
          locale: wartosc,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            _WolnyDelegat(),
          ],
          home: Builder(builder: (context) => Text(context.l10n.przelaczTytul)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Język aplikacji'), findsOneWidget);

    jezyk.value = const Locale('en');
    await tester.pump();
    expect(find.text('Język aplikacji'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('App language'), findsOneWidget);
  });

  testWidgets('Localizations.override: Intl.defaultLocale zostaje globalny', (
    tester,
  ) async {
    late String bezJezyka;
    late String zJezykiem;
    await uruchom(
      tester,
      [const Locale('pl')],
      ekran: Scaffold(
        body: Builder(
          builder: (context) => Localizations.override(
            context: context,
            locale: const Locale('en'),
            child: Builder(
              builder: (context) {
                final data = DateTime(2026, 12, 24);
                bezJezyka = DateFormat.yMMMMd().format(data);
                zJezykiem = DateFormat.yMMMMd(
                  Localizations.localeOf(context).toString(),
                ).format(data);
                return Text(context.l10n.przelaczTytul);
              },
            ),
          ),
        ),
      ),
    );
    expect(find.text('App language'), findsOneWidget);
    expect(Intl.defaultLocale, 'pl');
    expect(bezJezyka, '24 grudnia 2026');
    expect(zJezykiem, 'December 24, 2026');
  });

  testWidgets('Localizations.override ustawia też Directionality', (
    tester,
  ) async {
    late TextDirection kierunek;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Localizations.override(
            context: context,
            locale: const Locale('en'),
            child: Builder(
              builder: (context) {
                kierunek = Directionality.of(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    expect(kierunek, TextDirection.ltr);
  });

  test('klucz spoza allowList: ArgumentError', () async {
    final preferencje = await preferencjeTestowe();
    expect(
      () => preferencje.getString('przelacz.motyw'),
      throwsA(
        isA<ArgumentError>().having(
          (blad) => blad.message,
          'message',
          'przelacz.motyw is not included in the PreferencesFilter allowlist',
        ),
      ),
    );
  });

  test('setString zmienia pamięć podręczną od razu, przed zapisem', () async {
    final preferencje = await preferencjeTestowe();
    final zapis = preferencje.setString(WybranyJezyk.klucz, 'en');
    expect(preferencje.getString(WybranyJezyk.klucz), 'en');
    await zapis;
  });

  test('SynchronousFuture z wygenerowanego delegata', () {
    expect(
      AppLocalizations.delegate.load(const Locale('pl')),
      isA<SynchronousFuture<AppLocalizations>>(),
    );
  });
}
