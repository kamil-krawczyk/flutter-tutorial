// Moduł 2.6, ćwiczenie 3: kanalProjektu, który zamyka kanał na żywo,
// gdy nikt nie ogląda ekranu, i otwiera go po powrocie.
import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tablica/dane/na_zywo.dart';
import 'package:tablica/dane/repozytorium_zadan.dart';
import 'package:tablica/dane/wersja.dart';
import 'package:tablica/ui/zadania/kanal_projektu.dart';
import 'package:tablica/ui/zadania/zadania_projektu.dart';

part 'kanal_zamykany.g.dart';

@riverpod
Stream<StanKanalu> kanalZamykany(Ref ref, int projektId) async* {
  final repozytorium = ref.watch(repozytoriumZadanProvider);
  final obserwator = obserwatorProjektu(ref, projektId);
  // Ekran zasłonięty: kanał zamknięty. Po powrocie provider buduje się
  // od nowa i nadrabia od ostatniej zmiany w kopii. W samym onResume
  // Ref jest zablokowany, więc invalidateSelf dopiero w mikrozadaniu.
  ref
    ..onCancel(obserwator.stop)
    ..onResume(
      () => scheduleMicrotask(() {
        if (ref.mounted) ref.invalidateSelf();
      }),
    );

  void synchronizuj() {
    if (!ref.mounted) return;
    unawaited(
      ref.read(synchronizacjaProvider(projektId).notifier).synchronizuj(),
    );
  }

  // Od ostatniej zmiany w kopii: serwer odtworzy wszystko, co po niej.
  obserwator.lastSeq = await repozytorium.ostatniaZmiana(projektId);
  if (!ref.mounted) return;

  await for (final zdarzenie in obserwator.updates) {
    switch (zdarzenie) {
      case LiveAccessLost():
        break;
      case LiveConnected():
        // Kolejka z czasu bez połączenia albo kopia jeszcze niepobrana.
        if (!await repozytorium.aktualna(projektId)) synchronizuj();
        yield StanKanalu.polaczony;
      case LiveTaskChanged(:final event):
        if (!await repozytorium.zastosuj(projektId, event)) synchronizuj();
      case LiveResyncNeeded():
        synchronizuj();
      case LiveDisconnected():
        yield StanKanalu.rozlaczony;
      case LiveSessionEnded():
        // Tokeny usunął już TaskboardApi, a sesja przeszła w wygasłą.
        yield StanKanalu.zakonczony;
      case LiveUpgradeRequired():
        if (ref.mounted) {
          ref.read(wymaganaAktualizacjaProvider.notifier).zglos();
        }
        yield StanKanalu.zakonczony;
    }
  }
}
