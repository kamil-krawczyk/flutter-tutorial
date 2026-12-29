// plik: lib/m1_8/magazyn_tekstow.dart
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import 'paczka_tekstow.dart';
import 'zdalne_lokalizacje.dart';

/// Największa paczka, jaką przyjmujemy z serwera (w bajtach).
const najwiekszaPaczka = 256 * 1024;

/// Pobiera paczki tekstów z serwera i trzyma ostatnią dobrą w pamięci
/// podręcznej (shared_preferences).
class MagazynTekstow {
  MagazynTekstow({
    required this.adres,
    required this.klient,
    required this.preferencje,
    this.czasOczekiwania = const Duration(seconds: 3),
  });

  /// Katalog paczek, np. http://localhost:8801/teksty/v1/.
  final Uri adres;
  final http.Client klient;
  final SharedPreferencesWithCache preferencje;
  final Duration czasOczekiwania;

  /// Klucz paczki [jezyk] w preferencjach.
  static String kluczPamieci(String jezyk) => 'teksty.$jezyk';

  /// Klucze do allowList preferencji: po jednym na język aplikacji.
  static Set<String> get kluczePamieci => {
    for (final jezyk in AppLocalizations.supportedLocales)
      kluczPamieci(jezyk.languageCode),
  };

  /// Paczka zapisana przy poprzednim pobraniu albo null. Sprawdzana od
  /// nowa, bo zapis mógł powstać w innej wersji aplikacji.
  PaczkaTekstow? zPamieci(String jezyk) {
    final json = preferencje.getString(kluczPamieci(jezyk));
    if (json == null) return null;
    try {
      return _paczka(json, jezyk, ZrodloPaczki.pamiec);
    } on FormatException {
      return null;
    }
  }

  /// Pobiera paczkę [jezyk] z serwera i zapisuje ją, gdy jest nowsza od
  /// zapisanej. Przy każdym błędzie (sieć, czas, format) zwraca null.
  Future<PaczkaTekstow?> pobierz(String jezyk) async {
    try {
      final json = await _tresc(
        adres.resolve('$jezyk.json'),
      ).timeout(czasOczekiwania);
      if (json == null) return null;
      final paczka = _paczka(json, jezyk, ZrodloPaczki.serwer);
      if (paczka.wersja > (zPamieci(jezyk)?.wersja ?? 0)) {
        await preferencje.setString(kluczPamieci(jezyk), json);
      }
      return paczka;
    } on Exception {
      // TimeoutException, http.ClientException, FormatException…
      return null;
    }
  }

  /// Treść odpowiedzi albo null, gdy kod jest inny niż 200 lub paczka za duża.
  Future<String?> _tresc(Uri paczka) async {
    final odpowiedz = await klient.send(http.Request('GET', paczka));
    final bajty = BytesBuilder(copy: false);
    await for (final porcja in odpowiedz.stream) {
      bajty.add(porcja);
      // Wyjście z pętli anuluje strumień, a to przerywa pobieranie.
      if (odpowiedz.statusCode != 200 || bajty.length > najwiekszaPaczka) {
        return null;
      }
    }
    if (odpowiedz.statusCode != 200) return null;
    // Bez charset w nagłówku Response.body nie musi oznaczać UTF-8.
    return utf8.decode(bajty.takeBytes());
  }

  PaczkaTekstow _paczka(String json, String jezyk, ZrodloPaczki zrodlo) =>
      PaczkaTekstow.zJson(
        json,
        jezyk: jezyk,
        parametry: parametryTekstow,
        zrodlo: zrodlo,
      );
}
