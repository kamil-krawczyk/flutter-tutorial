import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_4/preferencje.dart';
import '../m2_4/aplikacja_akcentu.dart';
import '../m2_4/wybrany_akcent.dart';
import 'motyw_skorki.dart';
import 'skorka.dart';

part 'wybrana_skorka.g.dart';

/// Skórki dołączone do aplikacji, w kolejności na ekranie.
const sciezkiWbudowanych = [
  'assets/skorki/domyslna.json',
  'assets/skorki/kompaktowa.json',
  'assets/skorki/marka.json',
];

/// Wczytuje wbudowane skórki. Błąd w nich to błąd programisty: wyjątek.
Future<List<Skorka>> wczytajWbudowane(AssetBundle zasoby) async => [
  for (final sciezka in sciezkiWbudowanych)
    switch (wczytajSkorke(await zasoby.loadString(sciezka))) {
      SkorkaPoprawna(:final skorka) => skorka,
      SkorkaBledna(:final bledy) => throw StateError('$sciezka: $bledy'),
    },
];

/// Wbudowane skórki: wczytuje je main() przed runApp.
@Riverpod(keepAlive: true)
List<Skorka> wbudowaneSkorki(Ref ref) =>
    throw UnimplementedError('Podstaw skórki w ProviderScope(overrides:)');

@Riverpod(keepAlive: true)
http.Client klientHttp(Ref ref) {
  final klient = http.Client();
  ref.onDispose(klient.close);
  return klient;
}

/// Największy plik skórki, jaki przyjmujemy (64 KiB).
const najwiekszaSkorka = 64 * 1024;

/// Pobiera i sprawdza skórkę spod adresu [adres].
Future<WynikSkorki> pobierzSkorke(http.Client klient, Uri adres) async {
  SkorkaBledna blad(String kod) => SkorkaBledna([(kod: kod, pole: '$adres')]);
  // Tylko https; zwykłe http wyłącznie z tego komputera.
  final dozwolony =
      adres.isScheme('https') ||
      (adres.isScheme('http') && adres.host == 'localhost');
  if (!dozwolony) return blad('zlyAdres');
  final http.Response odpowiedz;
  try {
    odpowiedz = await klient.get(adres).timeout(const Duration(seconds: 10));
  } on Exception {
    // TimeoutException, http.ClientException (także CORS na webie)…
    return blad('bladSieci');
  }
  if (odpowiedz.statusCode != 200) return blad('bladSieci');
  if (odpowiedz.bodyBytes.length > najwiekszaSkorka) return blad('zaDuzy');
  try {
    // Bez charset `body` dekoduje Latin-1, jeśli typ to nie
    // application/json (moduł 1.8). JSON jest zawsze w UTF-8.
    return wczytajSkorke(utf8.decode(odpowiedz.bodyBytes));
  } on FormatException {
    return blad('zlyJson');
  }
}

/// Ostatnia skórka wczytana z adresu, zapamiętana jako tekst JSON.
@Riverpod(keepAlive: true)
class SkorkaZAdresu extends _$SkorkaZAdresu {
  static const klucz = 'skorki.zAdresu';

  @override
  Skorka? build() {
    final zapis = ref.watch(preferencjeProvider).getString(klucz);
    if (zapis == null) return null;
    // Zapis z innej wersji aplikacji mógł przestać być poprawny.
    return switch (wczytajSkorke(zapis)) {
      SkorkaPoprawna(:final skorka) => skorka,
      SkorkaBledna() => null,
    };
  }

  /// Pobiera skórkę i ją wybiera. Zwraca błędy; pusta lista: sukces.
  Future<List<BladSkorki>> wczytaj(Uri adres) async {
    final wynik = await pobierzSkorke(ref.read(klientHttpProvider), adres);
    switch (wynik) {
      case SkorkaBledna(:final bledy):
        return bledy;
      case SkorkaPoprawna(:final skorka)
          when ref.read(wbudowaneSkorkiProvider).any((s) => s.id == skorka.id):
        return [(kod: 'zajeteId', pole: 'id')];
      case SkorkaPoprawna(:final skorka, :final json):
        state = skorka;
        await ref.read(preferencjeProvider).setString(klucz, json);
        await ref.read(wybranaSkorkaProvider.notifier).ustaw(skorka.id);
        return const [];
    }
  }
}

/// Identyfikator skórki wybranej przez użytkownika.
@Riverpod(keepAlive: true)
class WybranaSkorka extends _$WybranaSkorka {
  static const klucz = 'skorki.skorka';

  @override
  String build() =>
      ref.watch(preferencjeProvider).getString(klucz) ?? 'domyslna';

  Future<void> ustaw(String id) async {
    state = id;
    await ref.read(preferencjeProvider).setString(klucz, id);
  }
}

/// Wbudowane skórki i ta z adresu, jeśli jest.
@riverpod
List<Skorka> dostepneSkorki(Ref ref) => [
  ...ref.watch(wbudowaneSkorkiProvider),
  ?ref.watch(skorkaZAdresuProvider),
];

/// Wybrana skórka; nieznany identyfikator daje pierwszą z listy.
@riverpod
Skorka aktywnaSkorka(Ref ref) {
  final id = ref.watch(wybranaSkorkaProvider);
  final skorki = ref.watch(dostepneSkorkiProvider);
  return skorki.firstWhere((s) => s.id == id, orElse: () => skorki.first);
}

/// Motywy ze skórki. Skórka bez stałej palety bierze akcent z modułu 2.4.
@riverpod
Motywy motywySkorki(Ref ref) {
  final skorka = ref.watch(aktywnaSkorkaProvider);
  final akcent = ref.watch(wybranyAkcentProvider);
  final paleta =
      skorka.paleta ??
      (
        kolor: ref.watch(zrodloAkcentuProvider),
        wariant: akcent.wariant,
        kontrast: akcent.kontrast,
      );
  return (
    jasny: motywSkorki(skorka, paleta, Brightness.light),
    ciemny: motywSkorki(skorka, paleta, Brightness.dark),
  );
}
