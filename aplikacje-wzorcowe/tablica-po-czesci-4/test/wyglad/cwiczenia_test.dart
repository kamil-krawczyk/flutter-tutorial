import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/l10n/app_localizations.dart';
import 'package:tablica/wspolne/skorki.dart';

/// Wartości `select` zapisane w szablonie ARB przy parametrze [parametr]
/// klucza [klucz].
List<Object?> wartosciSelect(String klucz, String parametr) {
  final szablon = jsonDecode(
    File('lib/l10n/app_pl.arb').readAsStringSync(),
  ) as Map<String, Object?>;
  final opis = szablon['@$klucz']! as Map<String, Object?>;
  final parametry = opis['placeholders']! as Map<String, Object?>;
  final wartosci = parametry[parametr]! as Map<String, Object?>;
  return wartosci['x-wartosci']! as List<Object?>;
}

void main() {
  // Ćwiczenie 3: kontrola spójności łapie literówki w gałęziach select,
  // ale nie wie, jakie wartości ma kod. Ten test pilnuje obu końców.
  test('ćwiczenie 3: akcenty i skórki mają nazwy w ARB', () {
    expect(wartosciSelect('ustawieniaKolor', 'kolor'), akcenty.keys.toList());
    expect(wartosciSelect('ustawieniaNazwaSkorki', 'skorka'), [
      for (final s in skorki) s.id,
    ]);
    // Brak gałęzi to gałąź other, czyli sam klucz. Po polsku nazwa bywa
    // równa kluczowi („zielony”), po angielsku i arabsku nigdy.
    for (final jezyk in ['en', 'ar']) {
      final l10n = lookupAppLocalizations(Locale(jezyk));
      for (final kolor in akcenty.keys) {
        expect(l10n.ustawieniaKolor(kolor), isNot(kolor), reason: jezyk);
      }
      for (final s in skorki) {
        expect(l10n.ustawieniaNazwaSkorki(s.id), isNot(s.id), reason: jezyk);
      }
    }
  });
}
