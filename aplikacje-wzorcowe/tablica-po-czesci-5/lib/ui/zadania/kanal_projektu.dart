import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../dane/na_zywo.dart';
import '../../dane/repozytorium_zadan.dart';
import '../../dane/wersja.dart';
import '../projekty/projekty.dart';
import 'zadania_projektu.dart';

part 'kanal_projektu.g.dart';

/// Stan kanału na żywo. Łączenie to AsyncLoading providera.
enum StanKanalu { polaczony, rozlaczony, zakonczony }

/// Kanał na żywo projektu: zmiany innych trafiają do lokalnej kopii,
/// a po każdym połączeniu kopia jest synchronizowana, jeśli trzeba.
@riverpod
Stream<StanKanalu> kanalProjektu(Ref ref, int projektId) async* {
  final repozytorium = ref.watch(repozytoriumZadanProvider);
  final obserwator = obserwatorProjektu(ref, projektId);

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
      case LiveAccessLost():
        // Bez projektu na liście ekran pokaże, że go nie ma.
        if (ref.mounted) ref.invalidate(projektyProvider);
        yield StanKanalu.zakonczony;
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
