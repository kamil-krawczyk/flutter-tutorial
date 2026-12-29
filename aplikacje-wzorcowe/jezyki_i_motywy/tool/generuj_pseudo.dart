import 'dart:convert';
import 'dart:io';

import 'package:jezyki_i_motywy/m1_7/generator_pseudo.dart';
import 'package:jezyki_i_motywy/m1_8/generator_zdalne.dart';

/// Generuje lib/wspolne/pseudo_lokalizacje.dart i
/// lib/m1_8/zdalne_lokalizacje.dart. Uruchom z katalogu projektu po każdym
/// `flutter gen-l10n`:
/// dart run tool/generuj_pseudo.dart
void main() {
  final zrodlo = File('lib/l10n/app_localizations.dart').readAsStringSync();
  const cel = 'lib/wspolne/pseudo_lokalizacje.dart';
  File(cel).writeAsStringSync(generujPseudo(zrodlo));
  stdout.writeln('Zapisano $cel: ${skladowe(zrodlo).length} tekstów');

  final szablon = File('lib/l10n/app_pl.arb').readAsStringSync();
  const zdalne = 'lib/m1_8/zdalne_lokalizacje.dart';
  final kod = generujZdalne(
    zrodlo,
    jsonDecode(szablon) as Map<String, Object?>,
  );
  File(zdalne).writeAsStringSync(kod);
  final ile = RegExp(r'paczka\.tekst\(').allMatches(kod).length;
  stdout.writeln('Zapisano $zdalne: $ile tekstów do nadpisania');
}
