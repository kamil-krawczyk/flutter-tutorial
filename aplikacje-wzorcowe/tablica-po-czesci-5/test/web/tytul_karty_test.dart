import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/l10n/app_localizations.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/aplikacja.dart';
import 'package:tablica/ui/nawigacja/trasy.dart';
import 'package:tablica/ui/nawigacja/tytul_karty.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';
import '../ui/projekt_koncowy_test.dart' show przygotujOkno;

void main() {
  test('tytuł karty dla każdego rodzaju ekranu', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('pl'));
    String tytul(String sciezka, {String? projekt, String? zadanie}) =>
        tytulKarty(l10n, (
          sciezka: sciezka,
          projekt: projekt,
          zadanie: zadanie,
        ));

    expect(tytul('/projekty'), 'Projekty – Tablica zadań');
    expect(tytul('/projekty/1', projekt: 'Dom'), 'Dom – Tablica zadań');
    expect(
      tytul('/projekty/1', projekt: 'Dom', zadanie: 'Mleko'),
      'Mleko · Dom – Tablica zadań',
    );
    expect(
      tytul('/projekty/1/czlonkowie', projekt: 'Dom'),
      'Członkowie · Dom – Tablica zadań',
    );
    expect(tytul('/logowanie'), 'Logowanie – Tablica zadań');
    expect(tytul('/nie-ma'), 'Nie ma takiej strony – Tablica zadań');
    // Dane jeszcze się wczytują: sama nazwa aplikacji.
    expect(tytul('/projekty/1'), 'Tablica zadań');
  });

  testWidgets('tytuł karty idzie za nawigacją i danymi', (tester) async {
    final tytuly = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (wywolanie) async {
        if (wywolanie.method ==
            'SystemChrome.setApplicationSwitcherDescription') {
          tytuly.add((wywolanie.arguments as Map)['label'] as String);
        }
        return null;
      },
    );
    przygotujOkno(tester, 1280, '/projekty/1');
    final serwer = AtrapaSerwera()..dodajZadanie('Mleko');
    final kontener = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(serwer.obsluz), bazaTestowa()],
    );
    await kontener
        .read(sesjaProvider.notifier)
        .zaloguj('ala@example.com', AtrapaSerwera.haslo);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: kontener,
        child: const AplikacjaTablicy(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tytuly.last, 'Dom – Tablica zadań');

    await tester.tap(find.byTooltip('Szczegóły'));
    await tester.pumpAndSettle();
    expect(tytuly.last, 'Mleko · Dom – Tablica zadań');

    kontener.read(routerProvider).go('/projekty');
    await tester.pumpAndSettle();
    expect(tytuly.last, 'Projekty – Tablica zadań');
    await rozbierz(tester);
  });
}
