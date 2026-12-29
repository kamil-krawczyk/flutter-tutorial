import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/dane/baza.dart';
import 'package:tablica/domena/model.dart';
import 'package:tablica/l10n/app_localizations.dart';
import 'package:tablica/pulpit/okno.dart';
import 'package:tablica/pulpit/rama.dart';
import 'package:tablica/pulpit/zasobnik.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:taskboard_shared/taskboard_shared.dart' show ProjectReplica;

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';

/// Ikona bez systemu: zapamiętuje, co aplikacja chciała pokazać.
class AtrapaIkony implements IkonaZasobnika {
  String? napis;
  String? podpowiedz;
  List<PozycjaMenu?> menu = const [];

  @override
  void ustaw({
    required String napis,
    required String podpowiedz,
    required List<PozycjaMenu?> menu,
  }) {
    this.napis = napis;
    this.podpowiedz = podpowiedz;
    this.menu = menu;
  }
}

Task zadanie(int id, {DateTime? termin, bool zrobione = false}) => Task(
  id: id,
  projectId: 1,
  title: 'Zadanie $id',
  done: zrobione,
  due: termin,
  version: 1,
  updatedAt: DateTime.utc(2026, 12, 1),
);

void main() {
  test(
    'do zrobienia: termin dziś albo wcześniej, niezrobione, swoje',
    () async {
      final baza = BazaTablicy(NativeDatabase.memory());
      addTearDown(baza.close);
      final dzis = DateTime.utc(2026, 12, 21);
      final ala = ProjectReplica(1)
        ..tasks.addAll({
          1: zadanie(1, termin: dzis),
          2: zadanie(2, termin: DateTime.utc(2026, 12, 20)), // zaległe
          3: zadanie(3, termin: DateTime.utc(2026, 12, 22)), // jutro
          4: zadanie(4), // bez terminu
          5: zadanie(5, termin: dzis, zrobione: true),
        });
      await baza.zapisz(ala, 'ala@example.com');
      // Kopia tego samego projektu u innego użytkownika urządzenia.
      final olek = ProjectReplica(1)..tasks[1] = zadanie(1, termin: dzis);
      await baza.zapisz(olek, 'olek@example.com');

      final liczby = baza.obserwujDoZrobienia('ala@example.com', dzis);
      expect(await liczby.first, 2);

      ala.tasks[3] = zadanie(3, termin: dzis);
      await baza.zapisz(ala, 'ala@example.com');
      expect(await liczby.first, 3);
    },
  );

  test('provider: dzisiejsza data, tylko zalogowany użytkownik', () async {
    final kontener = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(AtrapaSerwera().obsluz), bazaTestowa()],
    );
    // Provider autoDispose bez słuchacza znika, zanim odda pierwszą liczbę.
    kontener.listen(zadaniaNaDzisProvider, (_, _) {});
    final teraz = DateTime.now();
    final dzis = DateTime.utc(teraz.year, teraz.month, teraz.day);
    await kontener
        .read(bazaProvider)
        .zapisz(
          ProjectReplica(1)..tasks[1] = zadanie(1, termin: dzis),
          'ala@example.com',
        );
    expect(await kontener.read(zadaniaNaDzisProvider.future), 0);

    await kontener
        .read(sesjaProvider.notifier)
        .zaloguj('ala@example.com', AtrapaSerwera.haslo);
    expect(await kontener.read(zadaniaNaDzisProvider.future), 1);
  });

  testWidgets('ikona: liczba, podpowiedź i menu w języku aplikacji', (
    tester,
  ) async {
    final ikona = AtrapaIkony();
    final liczba = StreamController<int>();
    addTearDown(liczba.close);
    final jezyk = ValueNotifier(const Locale('pl'));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          oknoProvider.overrideWithValue(null),
          ikonaZasobnikaProvider.overrideWithValue(ikona),
          zadaniaNaDzisProvider.overrideWith((ref) => liczba.stream),
        ],
        child: ValueListenableBuilder(
          valueListenable: jezyk,
          builder: (_, locale, _) => MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const RamaPulpitu(child: SizedBox()),
          ),
        ),
      ),
    );
    expect(ikona.napis, '');
    expect(ikona.podpowiedz, 'Tablica zadań: nic na dziś');
    expect(
      [for (final p in ikona.menu) p?.etykieta],
      ['Pokaż okno', null, 'Zakończ Tablica zadań'],
    );

    liczba.add(5);
    await tester.pump();
    expect(ikona.napis, '5');
    expect(ikona.podpowiedz, 'Tablica zadań: 5 zadań na dziś');

    jezyk.value = const Locale('en');
    await tester.pumpAndSettle();
    expect(ikona.podpowiedz, 'Task board: 5 tasks due today');
    expect(ikona.menu.first?.etykieta, 'Show window');
  });
}
