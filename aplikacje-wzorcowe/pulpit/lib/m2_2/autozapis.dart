import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_2/notatnik.dart';
import '../m2_1/zapis.dart';
import 'sesja.dart';

part 'autozapis.g.dart';

/// Plik sesji. Podstawia go main() (w katalogu danych aplikacji) albo test.
@Riverpod(keepAlive: true)
File plikSesji(Ref ref) =>
    throw UnimplementedError('Podstaw plik sesji w overrides');

/// Zapisuje sesję sekundę po ostatniej zmianie notatnika i przed wyjściem.
/// Działa, dopóki ktoś go słucha (przywrocSesje słucha do końca programu).
@riverpod
class Autozapis extends _$Autozapis {
  static const opoznienie = Duration(seconds: 1);
  Timer? _odlozony;

  @override
  void build() {
    ref.listen(notatnikProvider, (_, _) {
      _odlozony?.cancel();
      _odlozony = Timer(opoznienie, zapisz);
    });
    final cyklZycia = AppLifecycleListener(
      onExitRequested: () async {
        await zapisz();
        return AppExitResponse.exit;
      },
    );
    ref.onDispose(() {
      _odlozony?.cancel();
      cyklZycia.dispose();
    });
  }

  Future<void> zapisz() async {
    _odlozony?.cancel();
    final json = sesjaDoJson(ref.read(notatnikProvider));
    await zapiszAtomowo(ref.read(plikSesjiProvider).path, utf8.encode(json));
  }
}

/// Wczytuje sesję do notatnika i włącza autozapis. Sesji z nowszej wersji
/// aplikacji nie wczytuje i autozapisu nie włącza, żeby jej nie nadpisać.
Future<OdczytSesji> przywrocSesje(ProviderContainer kontener) async {
  final plik = kontener.read(plikSesjiProvider);
  OdczytSesji odczyt;
  try {
    odczyt = odczytajSesje(await plik.readAsString());
  } on FileSystemException {
    odczyt = const BrakSesji(); // pierwszy start albo plik nieczytelny
  }
  if (odczyt is NowszaWersja) return odczyt;
  kontener.listen(autozapisProvider, (_, _) {});
  if (odczyt case Przywrocona(:final stan)) {
    kontener.read(notatnikProvider.notifier).przywroc(stan);
  }
  return odczyt;
}
