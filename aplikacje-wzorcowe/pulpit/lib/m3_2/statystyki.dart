import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:math';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';

import 'statystyki_c.dart';

/// Liczba słów i linii tekstu.
@immutable
class Statystyki {
  const Statystyki({required this.slowa, required this.linie});

  final int slowa;
  final int linie;

  @override
  bool operator ==(Object other) =>
      other is Statystyki && other.slowa == slowa && other.linie == linie;

  @override
  int get hashCode => Object.hash(slowa, linie);

  @override
  String toString() => 'Statystyki(slowa: $slowa, linie: $linie)';
}

/// Liczy w C. Wywołanie FFI jest synchroniczne: blokuje bieżący isolate,
/// dopóki C nie skończy.
Statystyki policzWC(String tekst) => policzBajty(utf8.encode(tekst));

/// Liczy w C tekst zapisany w UTF-8, np. bajty prosto z pliku.
Statystyki policzBajty(Uint8List bajty) {
  // Kopia tekstu w pamięci natywnej; malloc(0) mógłby zwrócić NULL.
  final wskaznik = malloc<Uint8>(max(bajty.length, 1));
  try {
    wskaznik.asTypedList(bajty.length).setAll(0, bajty);
    final wynik = statystykiPolicz(wskaznik, bajty.length);
    return Statystyki(slowa: wynik.slowa, linie: wynik.linie);
  } finally {
    malloc.free(wskaznik);
  }
}

/// To samo w osobnym isolate'cie: wątek UI w tym czasie rysuje klatki.
Future<Statystyki> policzWTle(String tekst) =>
    Isolate.run(() => policzWC(tekst));

/// Ten sam algorytm w Darcie, na jednostkach kodu UTF-16.
Statystyki policzWDarcie(String tekst) {
  var slowa = 0, linie = 1;
  var wSlowie = false;
  for (var i = 0; i < tekst.length; i++) {
    final znak = tekst.codeUnitAt(i);
    if (znak == 0x0A) linie++;
    final bialy =
        znak == 0x20 ||
        (znak >= 0x09 && znak <= 0x0D) ||
        (znak >= 0x80 && _bialyUnicode(znak));
    if (!bialy && !wSlowie) slowa++;
    wSlowie = !bialy;
  }
  return Statystyki(slowa: slowa, linie: linie);
}

bool _bialyUnicode(int znak) =>
    znak == 0xA0 ||
    znak == 0x1680 ||
    (znak >= 0x2000 && znak <= 0x200A) ||
    znak == 0x2028 ||
    znak == 0x2029 ||
    znak == 0x202F ||
    znak == 0x205F ||
    znak == 0x3000 ||
    znak == 0xFEFF;

/// Wersja z modułu 1.4: krótka, ale tworzy osobny String dla każdego słowa.
Statystyki policzRegExp(String tekst) => Statystyki(
  slowa: tekst.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).length,
  linie: '\n'.allMatches(tekst).length + 1,
);
