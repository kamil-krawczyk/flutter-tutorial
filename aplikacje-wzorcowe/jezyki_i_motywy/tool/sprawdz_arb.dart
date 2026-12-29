import 'dart:io';

import 'package:jezyki_i_motywy/m1_7/spojnosc_arb.dart';

/// Sprawdza pliki ARB projektu. Uruchom z katalogu projektu:
/// dart run tool/sprawdz_arb.dart
void main() {
  final konfiguracja = File('l10n.yaml').readAsStringSync();
  String opcja(String nazwa) => RegExp(
    '^$nazwa:\\s*(\\S+)',
    multiLine: true,
  ).firstMatch(konfiguracja)!.group(1)!;
  final katalog = opcja('arb-dir');
  final nazwaSzablonu = opcja('template-arb-file');

  final pliki = [
    for (final plik in Directory(katalog).listSync())
      if (plik is File && plik.path.endsWith('.arb'))
        PlikArb.zTekstu(plik.uri.pathSegments.last, plik.readAsStringSync()),
  ]..sort((a, b) => a.nazwa.compareTo(b.nazwa));
  final szablon = pliki.firstWhere((p) => p.nazwa == nazwaSzablonu);
  final tlumaczenia = pliki.where((p) => p != szablon);

  // Kod aplikacji i testów bez plików wygenerowanych: tych z katalogu ARB
  // i tych, które zaczynają się od „// Wygenerowane” (pseudolokalizacja).
  final zrodla = [
    for (final plik in [
      ...Directory('lib').listSync(recursive: true),
      ...Directory('test').listSync(recursive: true),
    ])
      if (plik is File &&
          plik.path.endsWith('.dart') &&
          !plik.path.startsWith('$katalog/'))
        plik.readAsStringSync(),
  ].where((kod) => !kod.startsWith('// Wygenerowane'));

  final uwagi = [
    ...sprawdzSpojnosc(szablon, tlumaczenia),
    ...nieuzywaneKlucze(szablon, zrodla),
  ];
  for (final uwaga in uwagi) {
    stderr.writeln(uwaga);
  }
  stdout.writeln(
    'Pliki ARB: ${pliki.length}, klucze w szablonie: ${szablon.klucze.length}, '
    'uwagi: ${uwagi.length}',
  );
  if (uwagi.isNotEmpty) exitCode = 1;
}
