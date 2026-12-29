import 'dart:io';

import 'generator_pseudo.dart';

/// Generuje lib/wspolne/pseudo_lokalizacje.dart. Uruchom z katalogu
/// projektu po każdym `flutter gen-l10n`:
/// dart run tool/generuj_pseudo.dart
void main() {
  final zrodlo = File('lib/l10n/app_localizations.dart').readAsStringSync();
  const cel = 'lib/wspolne/pseudo_lokalizacje.dart';
  File(cel).writeAsStringSync(generujPseudo(zrodlo));
  stdout.writeln('Zapisano $cel: ${skladowe(zrodlo).length} tekstów');
}
