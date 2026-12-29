import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/domena/model.dart';
import 'package:tablica/domena/repozytoria.dart';
import 'package:tablica/ui/projekty/projekty.dart';
import 'package:tablica/ui/zadania/ekran_zadan.dart';
import 'package:tablica/ui/zadania/kanal_projektu.dart';
import 'package:tablica/ui/zadania/zadania_projektu.dart';

import '../atrapy.dart';
import '../pomocnicze.dart';

Task zadanie(int id, String tytul, {bool zrobione = false}) => Task(
  id: id,
  projectId: 1,
  title: tytul,
  done: zrobione,
  due: null,
  version: 1,
  updatedAt: DateTime.utc(2026, 12, 14),
);

KopiaZadan kopia(List<Task> zadania, {bool pobrana = true}) =>
    (zadania: zadania, niewyslane: const {}, oczekujace: 0, pobrana: pobrana);

/// Ekran zadań bez serwera i bez bazy: każdy provider ekranu nadpisany.
List<Override> ekranBezDanych({
  required ProjectRole rola,
  required Stream<KopiaZadan> Function() zadania,
  required Future<WynikSynchronizacji> Function() synchronizacja,
}) => [
  projektProvider.overrideWith((ref, id) async => nowyProjekt(id, 'Dom', rola)),
  zadaniaProjektuProvider.overrideWithBuild((ref, notifier) => zadania()),
  synchronizacjaProvider.overrideWithBuild((ref, notifier) => synchronizacja()),
  kanalProjektuProvider.overrideWith(
    (ref, id) => Stream.value(StanKanalu.polaczony),
  ),
];

void main() {
  testWidgets('kopia jeszcze niepobrana: ładowanie', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: ekranBezDanych(
          rola: ProjectRole.owner,
          zadania: () => Stream.value(kopia([], pobrana: false)),
          synchronizacja: () => Completer<WynikSynchronizacji>().future,
        ),
        child: ramaTestu(const EkranZadan(projektId: 1)),
      ),
    );
    await tester.pump();
    expect(find.text('Dom'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('synchronizacja się nie udała: błąd z ponowieniem', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: ekranBezDanych(
          rola: ProjectRole.owner,
          zadania: () => Stream.value(kopia([], pobrana: false)),
          synchronizacja: () =>
              Future.error(http.ClientException('brak sieci')),
        ),
        child: ramaTestu(const EkranZadan(projektId: 1)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load tasks'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('dane: przeglądający nie ma pola ani usuwania', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: bezPonawiania,
        overrides: ekranBezDanych(
          rola: ProjectRole.viewer,
          zadania: () => Stream.value(
            kopia([zadanie(1, 'Mleko'), zadanie(2, 'Chleb', zrobione: true)]),
          ),
          synchronizacja: () =>
              Future.value((wyslane: 0, konflikty: <String>[])),
        ),
        child: ramaTestu(const EkranZadan(projektId: 1)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mleko'), findsOneWidget);
    expect(find.text('Chleb'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byTooltip('Delete'), findsNothing);
    expect(find.byTooltip('Changes by others appear live'), findsOneWidget);
  });
}
