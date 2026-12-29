import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/dane/preferencje.dart';
import 'package:tablica/dane/repozytorium_zadan.dart';
import 'package:tablica/l10n/app_localizations.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/aplikacja.dart';
import 'package:tablica/ui/logowanie/ekran_logowania.dart';
import 'package:tablica/ui/nawigacja/ekrany.dart';
import 'package:tablica/ui/nawigacja/trasy.dart';
import 'package:tablica/ui/projekty/ekran_projektow.dart';
import 'package:tablica/ui/ustawienia/ustawienia.dart';
import 'package:tablica/ui/zadania/ekran_zadan.dart';
import 'package:tablica/ui/zadania/kanal_projektu.dart';
import 'package:tablica/wspolne/rama.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';
import 'kanal_zamykany.dart';

/// Moduł 2.6, ćwiczenie 3: kanał projektu 1 oglądany przez [ekran],
/// który na chwilę zostaje zasłonięty (subskrypcja wstrzymana), a w tym
/// czasie ktoś dodaje zadanie „Chleb”. Wynik: ile kanałów otwarto.
Future<int> zaslonEkran(
  ProviderListenable<AsyncValue<StanKanalu>> Function(int) kanal,
) async {
  final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
  final container = ProviderContainer.test(
    retry: bezPonawiania,
    overrides: [
      polaczenieTestowe(serwer.obsluz, kanal: serwer.otworzKanal),
      bazaTestowa(),
    ],
  );
  await container
      .read(sesjaProvider.notifier)
      .zaloguj('ala@example.com', AtrapaSerwera.haslo);
  final repozytorium = container.read(repozytoriumZadanProvider);
  await repozytorium.synchronizuj(1);

  var polaczony = Completer<void>();
  final ekran = container.listen(kanal(1), (_, stan) {
    if (stan case AsyncData(value: StanKanalu.polaczony)) {
      if (!polaczony.isCompleted) polaczony.complete();
    }
  });
  await polaczony.future;

  ekran.pause(); // inny ekran zasłania listę
  serwer.dodajZadanie('Chleb');
  await Future<void>.delayed(const Duration(milliseconds: 50));
  polaczony = Completer<void>();
  ekran.resume();

  await repozytorium
      .obserwuj(1)
      .firstWhere((kopia) => kopia.zadania.any((z) => z.title == 'Chleb'))
      .timeout(const Duration(seconds: 5));
  return serwer.otwarteKanaly;
}

/// Ćwiczenie 1: każdy użytkownik ma projekt nazwany jego adresem.
Future<http.Response> serwerDwochUzytkownikow(http.Request zapytanie) async {
  return switch (zapytanie.url.path) {
    '/api/auth/login' => odpowiedzJson({
      'tokenType': 'Bearer',
      'accessToken': (jsonDecode(zapytanie.body) as Map)['email'],
      'refreshToken': 'r',
      'expiresIn': 900,
    }),
    '/api/auth/logout' => http.Response('', 204),
    '/api/projects' => odpowiedzJson([
      {
        'id': 1,
        'name': 'Projekt ${zapytanie.headers['authorization']!.substring(7)}',
        'createdAt': '2026-12-14T10:00:00.000Z',
        'role': 'owner',
      },
    ]),
    _ => odpowiedzProblem(404, 'Nie ma'),
  };
}

Future<void> zaloguj(WidgetTester tester, String email) async {
  await tester.enterText(find.byType(TextField).at(0), email);
  await tester.enterText(find.byType(TextField).at(1), AtrapaSerwera.haslo);
  await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
  await tester.pumpAndSettle();
}

/// Moduł 2.3, ćwiczenie 1: router tworzony w build korzenia.
class ZlyKorzen extends ConsumerWidget {
  const ZlyKorzen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sesja = ref.watch(sesjaProvider);
    return MaterialApp.router(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: GoRouter(
        redirect: (context, state) => przekierowanie(sesja, state.uri),
        routes: [
          GoRoute(path: '/', redirect: (_, _) => '/projekty'),
          GoRoute(path: '/start', builder: (_, _) => const EkranStartu()),
          GoRoute(
            path: '/logowanie',
            builder: (_, _) => const EkranLogowania(),
          ),
          GoRoute(
            path: '/projekty',
            builder: (_, _) => const EkranProjektow(),
            routes: [
              GoRoute(
                path: r':id(\d+)',
                builder: (_, state) => EkranZadan(
                  projektId: int.parse(state.pathParameters['id']!),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Moduł 2.7, ćwiczenie 2: data w języku z providera, a nie z MaterialApp.
class ZlyPodglad extends ConsumerWidget {
  const ZlyPodglad({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jezyk = ref.watch(jezykAplikacjiProvider).value?.languageCode;
    return Text(DateFormat.yMMMMEEEEd(jezyk).format(DateTime(2026, 12, 31)));
  }
}

/// Moduł 2.7, ćwiczenie 3: tryb motywu z przywracaniem wartości domyślnej.
class TrybMotywuZPrzywracaniem extends TrybMotywu {
  Future<void> przywroc() async {
    await ref.read(preferencjeProvider).remove(TrybMotywu.klucz);
    ref.invalidateSelf();
  }
}

void main() {
  testWidgets('ćwiczenie 1: inny użytkownik, inne projekty', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: [polaczenieTestowe(serwerDwochUzytkownikow), bazaTestowa()],
        child: const AplikacjaTablicy(),
      ),
    );
    // Najpierw ekran startu: sesja wczytuje się z magazynu.
    await tester.pumpAndSettle();
    await zaloguj(tester, 'ala@example.com');
    expect(find.text('Projekt ala@example.com'), findsOneWidget);

    await tester.tap(find.byTooltip('Log out'));
    await tester.pumpAndSettle();
    await zaloguj(tester, 'olek@example.com');
    expect(find.text('Projekt olek@example.com'), findsOneWidget);
  });

  testWidgets('ćwiczenie 3: usunięcie zadania, którego już nie ma', (
    tester,
  ) async {
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: [polaczenieTestowe(serwer.obsluz), bazaTestowa()],
        child: const AplikacjaTablicy(),
      ),
    );
    // Najpierw ekran startu: sesja wczytuje się z magazynu.
    await tester.pumpAndSettle();
    await zaloguj(tester, 'ala@example.com');
    await tester.tap(find.text('Dom'));
    await tester.pumpAndSettle();

    serwer.zadania.remove(1); // Olek usunął je na innym urządzeniu
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();

    // Od modułu 2.4: 404 przy usuwaniu to sukces, zadanie znika z listy.
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Mleko'), findsNothing);
    await rozbierz(tester);
  });

  testWidgets('moduł 2.3, ćwiczenie 1: router w build gubi cel', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: [
          polaczenieTestowe((AtrapaSerwera()..dodajZadanie('Mleko')).obsluz),
        ],
        child: const ZlyKorzen(),
      ),
    );
    await tester.pumpAndSettle();
    GoRouter.of(tester.element(find.byType(EkranLogowania))).go('/projekty/1');
    await tester.pumpAndSettle();
    await zaloguj(tester, 'ala@example.com');

    // Nowy router zaczął od początku: projekty zamiast zadań projektu Dom.
    expect(find.text('Projects'), findsOneWidget);
    expect(find.text('Mleko'), findsNothing);
  });

  testWidgets('moduł 2.3, ćwiczenie 3: uszkodzony zapis sesji', (tester) async {
    final preferencje = SharedPreferencesAsync();
    await preferencje.setString('email', 'ala@example.com');
    await preferencje.setString('tokeny', '{"accessToken": "a"');
    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: [polaczenieTestowe(AtrapaSerwera().obsluz)],
        child: const AplikacjaTablicy(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Log in'), findsOneWidget);

    // Logowanie działa: TaskboardApi czyta tokeny przed każdym zapytaniem.
    await zaloguj(tester, 'ala@example.com');
    expect(
      find.text('Logged in as \u2068ala@example.com\u2069'),
      findsOneWidget,
    );
  });

  test('moduł 2.6, ćwiczenie 3: bez zmian kanał zostaje otwarty', () async {
    expect(await zaslonEkran(kanalProjektuProvider.call), 1);
  });

  test('moduł 2.6, ćwiczenie 3: onCancel zamyka, onResume otwiera', () async {
    expect(await zaslonEkran(kanalZamykanyProvider.call), 2);
  });

  testWidgets('moduł 2.7, ćwiczenie 2: podgląd z providera, język systemu', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('pl')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      ProviderScope(child: ramaTestu(const ZlyPodglad())),
    );
    await tester.pumpAndSettle();
    // Aplikacja jest po polsku, a data po angielsku.
    expect(find.text('Thursday, December 31, 2026'), findsOneWidget);
  });

  test('moduł 2.7, ćwiczenie 3: przywrócenie wartości domyślnej', () async {
    final kontener = ProviderContainer.test(
      overrides: [
        trybMotywuProvider.overrideWith(TrybMotywuZPrzywracaniem.new),
      ],
    );
    final tryb = kontener.read(trybMotywuProvider.notifier);
    await tryb.ustaw(ThemeMode.dark);
    await (tryb as TrybMotywuZPrzywracaniem).przywroc();
    expect(
      await kontener.read(trybMotywuProvider.future),
      trybMotywuUruchomienia(),
    );
    expect(await SharedPreferencesAsync().getString(TrybMotywu.klucz), isNull);
  });
}
