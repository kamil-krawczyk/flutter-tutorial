// plik: lib/m1_8/paczka_tekstow.dart
import 'dart:convert';

import 'package:intl/message_format.dart';

import '../m1_7/spojnosc_arb.dart';

/// Wersja formatu paczki, którą rozumie ta wersja aplikacji.
const formatPaczki = 1;

/// Najdłuższy tekst, jaki przyjmujemy z serwera.
const najdluzszyTekst = 1000;

/// Skąd pochodzi paczka.
enum ZrodloPaczki { serwer, pamiec }

/// Paczka tekstów z serwera po sprawdzeniu: tylko komunikaty, które ta
/// wersja aplikacji umie pokazać.
class PaczkaTekstow {
  PaczkaTekstow._(
    this.jezyk,
    this.wersja,
    this.zrodlo,
    this._komunikaty,
    this.odrzucone,
  );

  /// Sprawdza paczkę w formacie:
  /// `{"format": 1, "jezyk": "pl", "wersja": 3, "teksty": {"klucz": "…"}}`.
  ///
  /// [jezyk] to język, o który prosiliśmy, a [parametry] to argumenty każdego
  /// klucza, który wolno nadpisać. Błędny pojedynczy tekst trafia do [odrzucone], błędna całość rzuca
  /// [FormatException].
  factory PaczkaTekstow.zJson(
    String json, {
    required String jezyk,
    required Map<String, List<String>> parametry,
    required ZrodloPaczki zrodlo,
  }) {
    final dane = jsonDecode(json);
    if (dane case {
      'format': final int format,
      'jezyk': final String jezykPaczki,
      'wersja': final int wersja,
      'teksty': final Map<String, Object?> teksty,
    }) {
      if (format != formatPaczki) {
        throw FormatException('Nieznany format paczki: $format');
      }
      if (jezykPaczki != jezyk) {
        throw FormatException('Paczka dla „$jezykPaczki”, a nie „$jezyk”');
      }
      final komunikaty = <String, MessageFormat>{};
      final odrzucone = <String, String>{};
      for (final MapEntry(key: klucz, value: tekst) in teksty.entries) {
        final blad = _sprawdz(tekst, parametry[klucz], jezyk);
        if (blad != null) {
          odrzucone[klucz] = blad;
        } else {
          komunikaty[klucz] = MessageFormat(tekst as String, locale: jezyk);
        }
      }
      return PaczkaTekstow._(jezyk, wersja, zrodlo, komunikaty, odrzucone);
    }
    throw const FormatException('Paczka bez pól format, jezyk, wersja, teksty');
  }

  final String jezyk;
  final int wersja;
  final ZrodloPaczki zrodlo;
  final Map<String, MessageFormat> _komunikaty;

  /// Klucze odrzucone przy sprawdzaniu, z powodem.
  final Map<String, String> odrzucone;

  /// Czy paczka nadpisuje tekst [klucz].
  bool ma(String klucz) => _komunikaty.containsKey(klucz);

  /// Tekst [klucz] z argumentami albo null, gdy paczka go nie ma.
  String? tekst(String klucz, Map<String, Object> argumenty) {
    final wynik = _komunikaty[klucz]?.formatIgnoringPound(argumenty);
    // {kto, plural, …} z tekstem zamiast liczby: MessageFormat nie rzuca,
    // tylko wstawia do wyniku „Invalid parameter”.
    return wynik == null || wynik.contains('Invalid parameter') ? null : wynik;
  }
}

/// Powód odrzucenia tekstu albo null, gdy tekst jest dobry.
String? _sprawdz(Object? tekst, List<String>? dozwolone, String jezyk) {
  if (dozwolone == null) return 'klucz nieznany albo nie do nadpisania';
  if (tekst is! String) return 'wartość nie jest tekstem';
  if (tekst.length > najdluzszyTekst) return 'tekst za długi';
  final Rozbior rozbior;
  try {
    rozbior = rozbierz(tekst);
  } on FormatException catch (e) {
    return 'błąd składni: ${e.message}';
  }
  final obce = rozbior.argumenty.difference(dozwolone.toSet());
  if (obce.isNotEmpty) return 'nieznane argumenty: ${obce.join(', ')}';
  // Np. {kiedy, date, ::yMMMd}: MessageFormat nie rzuca, tylko wstawia
  // do tekstu „Undefined parameter”.
  if (rozbior.zFormatem.isNotEmpty) {
    return 'format, którego MessageFormat nie obsługuje: '
        '${rozbior.zFormatem.join(', ')}';
  }
  for (final wybor in rozbior.wybory) {
    if (!wybor.przypadki.contains('other')) {
      return '${wybor.rodzaj} {${wybor.argument}} bez other';
    }
  }
  // MessageFormat rozbiera tekst dopiero przy pierwszym formatowaniu
  // i rzuca AssertionError, a nie wyjątek.
  try {
    MessageFormat(
      tekst,
      locale: jezyk,
    ).formatIgnoringPound({for (final a in dozwolone) a: 1});
  } catch (e) {
    return 'MessageFormat: $e';
  }
  return null;
}
