import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jezyki_i_motywy/m1_8/magazyn_tekstow.dart';
import 'package:jezyki_i_motywy/m1_8/z_serwera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Magazyn z klientem, który po [opoznienie] odpowiada plikiem
/// `serwer_tekstow/v1/<język>.json` albo kodem [kod].
Future<MagazynTekstow> magazyn({
  Duration opoznienie = Duration.zero,
  int kod = 200,
}) async {
  final paczki = {
    for (final jezyk in ['pl', 'en'])
      '$jezyk.json': File('serwer_tekstow/v1/$jezyk.json').readAsBytesSync(),
  };
  return MagazynTekstow(
    adres: Uri.parse('http://localhost/teksty/v1/'),
    klient: MockClient((zadanie) async {
      if (opoznienie > Duration.zero) await Future<void>.delayed(opoznienie);
      final plik = paczki[zadanie.url.pathSegments.last];
      if (kod != 200 || plik == null) return http.Response('', 404);
      return http.Response.bytes(plik, 200);
    }),
    preferencje: await SharedPreferencesWithCache.create(
      cacheOptions: SharedPreferencesWithCacheOptions(
        allowList: MagazynTekstow.kluczePamieci,
      ),
    ),
  );
}

/// Kod inny niż 200 przerywa pobieranie w środku `await for`. Anulowanie
/// strumienia kończy się poza sztucznym czasem testu, więc trzeba na chwilę
/// oddać sterowanie prawdziwej pętli zdarzeń.
Future<void> poPobraniu(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
}

Future<void> uruchom(WidgetTester tester, MagazynTekstow m) =>
    tester.pumpWidget(ProviderScope(child: AplikacjaZSerwera(magazyn: m)));

void main() {
  testWidgets('pierwsze uruchomienie: ekran czeka na serwer', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final m = await magazyn(opoznienie: const Duration(seconds: 1));
    await uruchom(tester, m);
    // Delegat jeszcze czeka: zamiast ekranu jest pusty SizedBox.
    expect(find.byType(EkranZSerwera), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Teksty z serwera, wersja 3'), findsOneWidget);
    expect(find.text('Odrzucono 2 teksty z serwera'), findsOneWidget);
    expect(
      find.text(
        'Witaj w dzienniku zespołu! Nowość: zdarzenia z całego tygodnia',
      ),
      findsOneWidget,
    );
    expect(find.text('Ala dodała do tablicy 3 zadania'), findsOneWidget);
    expect(find.text('arbDodalZadania: z serwera'), findsOneWidget);
    // Tekst z nieznanym argumentem odrzucony: wbudowany.
    expect(find.text('Olek zamknął projekt Strona'), findsOneWidget);
    expect(find.text('arbZamknalProjekt: wbudowany'), findsOneWidget);
  });

  testWidgets('następne uruchomienie: od razu z pamięci', (tester) async {
    final m = await magazyn(opoznienie: const Duration(seconds: 1));
    await tester.runAsync(() => m.pobierz('en'));
    await uruchom(tester, m);
    expect(find.text('Texts from the cache, version 3'), findsOneWidget);
    expect(find.text('Someone added a task to the board'), findsNothing);
    expect(find.text('Ala added 3 tasks to the board'), findsOneWidget);
    // Pobieranie w tle kończy się bez zmiany ekranu.
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Texts from the cache, version 3'), findsOneWidget);
  });

  testWidgets('serwer nie działa: teksty wbudowane', (tester) async {
    await uruchom(tester, await magazyn(kod: 500));
    await poPobraniu(tester);
    expect(find.text('Texts built into the app'), findsOneWidget);
    expect(find.text('Welcome to the team log'), findsOneWidget);
    expect(find.textContaining('accepted'), findsNothing);
  });

  testWidgets('arabski: serwer nie ma paczki, teksty wbudowane', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('ar')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await uruchom(tester, await magazyn());
    await poPobraniu(tester);
    expect(find.text('نصوص مدمجة في التطبيق'), findsOneWidget);
  });
}
