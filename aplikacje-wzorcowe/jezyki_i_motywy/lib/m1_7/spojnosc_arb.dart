// plik: lib/m1_7/spojnosc_arb.dart
import 'dart:convert';

import 'package:intl/intl.dart';

/// Plik ARB: nazwa i wpisy (klucze tekstów i ich metadane `@klucz`).
class PlikArb {
  PlikArb(this.nazwa, this.wpisy);

  factory PlikArb.zTekstu(String nazwa, String tekst) =>
      PlikArb(nazwa, jsonDecode(tekst) as Map<String, Object?>);

  final String nazwa;
  final Map<String, Object?> wpisy;

  /// Język z `@@locale`, a gdy go brak, z nazwy pliku (app_pl.arb → pl).
  String get jezyk =>
      wpisy['@@locale'] as String? ??
      RegExp(r'_([a-zA-Z_]+)\.arb$').firstMatch(nazwa)!.group(1)!;

  /// Klucze tekstów, bez metadanych.
  Iterable<String> get klucze => wpisy.keys.where((k) => !k.startsWith('@'));

  String tekst(String klucz) => wpisy[klucz]! as String;

  /// Opis dla tłumacza z `@klucz.description` albo null.
  String? opis(String klucz) =>
      (wpisy['@$klucz'] as Map<String, Object?>?)?['description'] as String?;

  /// Wartości argumentu select z `@klucz.placeholders.argument.x-wartosci`.
  List<String>? wartosci(String klucz, String argument) {
    final metadane = wpisy['@$klucz'] as Map<String, Object?>?;
    final placeholdery = metadane?['placeholders'] as Map<String, Object?>?;
    final opis = placeholdery?[argument] as Map<String, Object?>?;
    return (opis?['x-wartosci'] as List<Object?>?)?.cast<String>();
  }
}

/// Jeden znaleziony problem.
class Uwaga {
  const Uwaga(this.plik, this.klucz, this.opis);

  final String plik;
  final String klucz;
  final String opis;

  @override
  String toString() => '$plik: $klucz: $opis';
}

/// Rozgałęzienie komunikatu: `{argument, plural|select, przypadek{…} …}`.
typedef Wybor = ({String argument, String rodzaj, Set<String> przypadki});

/// Wynik rozbioru komunikatu ICU: użyte argumenty, te z nich, które mają
/// format (`{kiedy, date, ::yMMMd}`), i rozgałęzienia.
typedef Rozbior = ({
  Set<String> argumenty,
  Set<String> zFormatem,
  List<Wybor> wybory,
});

/// Rozbiera komunikat ICU w składni, którą przyjmuje gen-l10n bez
/// `use-escaping`. Rzuca [FormatException] przy błędzie składni.
Rozbior rozbierz(String komunikat) {
  final parser = _Parser(komunikat);
  parser.tekst();
  if (parser.i < komunikat.length) parser.blad('nadmiarowe „}”');
  return (
    argumenty: parser.argumenty,
    zFormatem: parser.zFormatem,
    wybory: parser.wybory,
  );
}

class _Parser {
  _Parser(this.s);

  final String s;
  int i = 0;
  final argumenty = <String>{};
  final zFormatem = <String>{};
  final wybory = <Wybor>[];

  Never blad(String co) => throw FormatException(co, s, i);

  /// Zwykły tekst z argumentami, do „}” zamykającego albo do końca.
  void tekst() {
    while (i < s.length && s[i] != '}') {
      if (s[i] == '{') {
        argument();
      } else {
        i++;
      }
    }
  }

  void argument() {
    i++; // „{”
    final nazwa = slowo();
    if (nazwa.isEmpty) blad('pusty argument');
    argumenty.add(nazwa);
    if (znak() == '}') {
      i++;
      return;
    }
    oczekuj(',');
    final rodzaj = slowo();
    if (rodzaj != 'plural' && rodzaj != 'select') {
      // Format daty albo liczby, np. {kiedy, date, ::yMMMd}: pomijamy
      // treść i zapamiętujemy tylko nazwę (przyda się w module 1.8).
      zFormatem.add(nazwa);
      while (i < s.length && s[i] != '}') {
        i++;
      }
      oczekuj('}');
      return;
    }
    oczekuj(',');
    final przypadki = <String>{};
    while (znak() != '}') {
      final start = i;
      while (i < s.length && s[i] != '{' && s[i] != '}') {
        i++;
      }
      final przypadek = s.substring(start, i).trim();
      if (przypadek.isEmpty) blad('przypadek bez nazwy');
      oczekuj('{');
      tekst();
      oczekuj('}');
      przypadki.add(przypadek);
    }
    i++; // „}”
    wybory.add((argument: nazwa, rodzaj: rodzaj, przypadki: przypadki));
  }

  /// Następny znak po spacjach.
  String znak() {
    while (i < s.length && s[i].trim().isEmpty) {
      i++;
    }
    if (i == s.length) blad('brak „}”');
    return s[i];
  }

  void oczekuj(String c) {
    if (znak() != c) blad('oczekiwano „$c”');
    i++;
  }

  String slowo() {
    znak();
    final start = i;
    while (i < s.length && RegExp(r'\w').hasMatch(s[i])) {
      i++;
    }
    return s.substring(start, i);
  }
}

/// Formy liczby mnogiej, które intl wybiera dla [jezyk]. Wynik pochodzi
/// z tej samej funkcji, której używa wygenerowany kod.
Set<String> formyLiczbyMnogiej(String jezyk) {
  final probki = [for (var n = 0; n <= 200; n++) n, 0.5, 1.5, 2.5, 5.5];
  return {
    for (final n in probki)
      Intl.pluralLogic(
        n,
        locale: jezyk,
        useExplicitNumberCases: false,
        zero: 'zero',
        one: 'one',
        two: 'two',
        few: 'few',
        many: 'many',
        other: 'other',
      ),
  };
}

/// Sprawdza szablon i tłumaczenia: to, czego gen-l10n nie zgłasza albo
/// zgłasza tylko liczbą.
List<Uwaga> sprawdzSpojnosc(PlikArb szablon, Iterable<PlikArb> tlumaczenia) {
  final uwagi = <Uwaga>[];
  final wzorce = <String, Rozbior>{};
  for (final klucz in szablon.klucze) {
    if (szablon.opis(klucz)?.trim().isEmpty ?? true) {
      uwagi.add(Uwaga(szablon.nazwa, klucz, 'brak opisu dla tłumacza'));
    }
    final rozbior = _rozbierz(szablon, klucz, uwagi);
    if (rozbior == null) continue;
    wzorce[klucz] = rozbior;
    _sprawdzWybory(szablon, klucz, rozbior, szablon, uwagi);
  }

  for (final plik in tlumaczenia) {
    for (final klucz in szablon.klucze) {
      if (!plik.wpisy.containsKey(klucz)) {
        uwagi.add(Uwaga(plik.nazwa, klucz, 'brak tłumaczenia'));
      }
    }
    for (final klucz in plik.klucze) {
      final wzorzec = wzorce[klucz];
      if (!szablon.wpisy.containsKey(klucz)) {
        uwagi.add(Uwaga(plik.nazwa, klucz, 'klucza nie ma w szablonie'));
        continue;
      }
      final rozbior = _rozbierz(plik, klucz, uwagi);
      if (rozbior == null || wzorzec == null) continue;
      for (final a in rozbior.argumenty.difference(wzorzec.argumenty)) {
        uwagi.add(Uwaga(plik.nazwa, klucz, 'argument {$a} spoza szablonu'));
      }
      for (final a in wzorzec.argumenty.difference(rozbior.argumenty)) {
        uwagi.add(Uwaga(plik.nazwa, klucz, 'brak argumentu {$a}'));
      }
      _sprawdzWybory(plik, klucz, rozbior, szablon, uwagi);
    }
  }
  return uwagi;
}

Rozbior? _rozbierz(PlikArb plik, String klucz, List<Uwaga> uwagi) {
  try {
    return rozbierz(plik.tekst(klucz));
  } on FormatException catch (e) {
    uwagi.add(Uwaga(plik.nazwa, klucz, 'błąd składni: ${e.message}'));
    return null;
  }
}

/// Formy liczby mnogiej języka pliku i wartości select z `x-wartosci`.
void _sprawdzWybory(
  PlikArb plik,
  String klucz,
  Rozbior r,
  PlikArb szablon,
  List<Uwaga> uwagi,
) {
  final formy = formyLiczbyMnogiej(plik.jezyk);
  for (final wybor in r.wybory) {
    final Set<String> brak;
    if (wybor.rodzaj == 'plural') {
      brak = formy.difference(wybor.przypadki);
    } else {
      final wartosci = szablon.wartosci(klucz, wybor.argument);
      // Bez listy wartości nie wiadomo, co jest literówką.
      if (wartosci == null) continue;
      brak = wybor.przypadki.difference({...wartosci, 'other'});
    }
    if (brak.isNotEmpty) {
      final co = wybor.rodzaj == 'plural' ? 'brak form' : 'nieznane wartości';
      uwagi.add(
        Uwaga(
          plik.nazwa,
          klucz,
          '${wybor.rodzaj} {${wybor.argument}}: $co ${brak.join(', ')}',
        ),
      );
    }
  }
}

/// Klucze szablonu, których nie widać w żadnym ze [zrodla] jako `.klucz`.
List<Uwaga> nieuzywaneKlucze(PlikArb szablon, Iterable<String> zrodla) {
  final kod = zrodla.join('\n');
  return [
    for (final klucz in szablon.klucze)
      if (!RegExp(
        r'\.\s*'
        '$klucz'
        r'\b',
      ).hasMatch(kod))
        Uwaga(szablon.nazwa, klucz, 'klucz nieużywany w kodzie'),
  ];
}
