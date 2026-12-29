import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/ui/aplikacja.dart';
import 'package:tablica/ui/ustawienia/ustawienia.dart';
import 'package:tablica/wspolne/rama.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';

/// Jasność motywu, który widzi widget znaleziony przez [szukany].
Brightness jasnosc(WidgetTester tester, Finder szukany) =>
    Theme.of(tester.element(szukany)).brightness;

/// Tytuł ekranu na pasku ("Log in" jest też na przycisku).
Finder tytul(String tekst) => find.widgetWithText(AppBar, tekst);

Future<void> uruchom(WidgetTester tester) async {
  tester.platformDispatcher.localesTestValue = [const Locale('pl')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  await tester.pumpWidget(
    ProviderScope(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(AtrapaSerwera().obsluz), bazaTestowa()],
      child: const AplikacjaTablicy(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('bez zapisanego wyboru: wartości z --dart-define', () async {
    final kontener = ProviderContainer.test();
    expect(
      await kontener.read(jezykAplikacjiProvider.future),
      jezykUruchomienia(),
    );
    expect(
      await kontener.read(trybMotywuProvider.future),
      trybMotywuUruchomienia(),
    );
  });

  test('wybór przetrwa ponowne uruchomienie', () async {
    final pierwszy = ProviderContainer.test();
    await pierwszy.read(jezykAplikacjiProvider.notifier).ustaw(null);
    await pierwszy.read(trybMotywuProvider.notifier).ustaw(ThemeMode.dark);
    pierwszy.dispose();

    // „Restart”: nowy kontener, ten sam magazyn preferencji.
    final drugi = ProviderContainer.test();
    // Zapisane „jak w systemie” wygrywa z --dart-define=JEZYK.
    expect(await drugi.read(jezykAplikacjiProvider.future), isNull);
    expect(await drugi.read(trybMotywuProvider.future), ThemeMode.dark);
  });

  test('wybór w trakcie wczytywania nie przepada', () async {
    final kontener = ProviderContainer.test();
    kontener.read(trybMotywuProvider); // build ruszył, jeszcze trwa
    await kontener.read(trybMotywuProvider.notifier).ustaw(ThemeMode.dark);
    expect(kontener.read(trybMotywuProvider).value, ThemeMode.dark);
  });

  testWidgets('przełączenie zmienia teksty i motyw w locie', (tester) async {
    // Okno, w którym cały ekran ustawień mieści się bez przewijania.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await uruchom(tester);
    await tester.tap(find.byTooltip('Ustawienia'));
    await tester.pumpAndSettle();
    // Język, motyw i rozmiar tekstu.
    expect(find.text('Jak w systemie'), findsNWidgets(3));
    expect(find.text('czwartek, 31 grudnia 2026'), findsOneWidget);
    expect(find.text('1\u00a0234\u00a0567,89'), findsOneWidget);
    expect(jasnosc(tester, tytul('Ustawienia')), Brightness.light);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(tytul('Settings'), findsOneWidget);
    expect(find.text('Thursday, December 31, 2026'), findsOneWidget);
    expect(find.text('1,234,567.89'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(jasnosc(tester, tytul('Settings')), Brightness.dark);

    // Powrót: ekran pod spodem też jest już po angielsku i ciemny.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(jasnosc(tester, tytul('Log in')), Brightness.dark);

    final preferencje = SharedPreferencesAsync();
    expect(await preferencje.getString(JezykAplikacji.klucz), 'en');
    expect(await preferencje.getString(TrybMotywu.klucz), 'dark');
    await rozbierz(tester);
  });

  testWidgets('jak w systemie: zmiana w systemie działa bez restartu', (
    tester,
  ) async {
    await uruchom(tester);
    expect(tytul('Logowanie'), findsOneWidget);
    expect(jasnosc(tester, tytul('Logowanie')), Brightness.light);

    // Użytkownik zmienia język i wygląd systemu (albo przeglądarki).
    tester.platformDispatcher.localesTestValue = [const Locale('en')];
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpAndSettle();
    expect(tytul('Log in'), findsOneWidget);
    expect(jasnosc(tester, tytul('Log in')), Brightness.dark);

    // Wybór w ustawieniach ma pierwszeństwo przed systemem.
    final kontener = ProviderScope.containerOf(
      tester.element(find.byType(AplikacjaTablicy)),
    );
    await kontener
        .read(jezykAplikacjiProvider.notifier)
        .ustaw(const Locale('pl'));
    await kontener.read(trybMotywuProvider.notifier).ustaw(ThemeMode.light);
    await tester.pumpAndSettle();
    expect(tytul('Logowanie'), findsOneWidget);
    expect(jasnosc(tester, tytul('Logowanie')), Brightness.light);
    await rozbierz(tester);
  });

  group('pierwsza klatka', () {
    setUp(() async {
      // Zapis z poprzedniego uruchomienia.
      final preferencje = SharedPreferencesAsync();
      await preferencje.setString(JezykAplikacji.klucz, 'en');
      await preferencje.setString(TrybMotywu.klucz, 'dark');
    });

    testWidgets('bez wczytania przed runApp: najpierw wygląd domyślny', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          retry: bezPonawiania,
          overrides: [polaczenieTestowe(AtrapaSerwera().obsluz), bazaTestowa()],
          child: const AplikacjaTablicy(),
        ),
      );
      final ekran = find.byType(Scaffold);
      expect(jasnosc(tester, ekran), Brightness.light);
      await tester.pumpAndSettle();
      expect(jasnosc(tester, ekran), Brightness.dark);
      await rozbierz(tester);
    });

    testWidgets('wczytane przed runApp: od razu zapisany wygląd', (
      tester,
    ) async {
      final kontener = ProviderContainer.test(
        retry: bezPonawiania,
        overrides: [polaczenieTestowe(AtrapaSerwera().obsluz), bazaTestowa()],
      );
      // Jak w main(): czekamy na oba, zanim cokolwiek się narysuje.
      await kontener.read(jezykAplikacjiProvider.future);
      await kontener.read(trybMotywuProvider.future);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: kontener,
          child: const AplikacjaTablicy(),
        ),
      );
      expect(jasnosc(tester, find.byType(Scaffold)), Brightness.dark);
      await tester.pumpAndSettle();
      expect(tytul('Log in'), findsOneWidget);
      await rozbierz(tester);
    });
  });
}
