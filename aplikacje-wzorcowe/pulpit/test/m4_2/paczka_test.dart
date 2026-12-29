import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Wartość klucza z pliku .desktop (linia „klucz=wartość”).
String wpis(List<String> linie, String klucz) => linie
    .firstWhere((l) => l.startsWith('$klucz='))
    .substring(klucz.length + 1);

void main() {
  final cmake = File('linux/CMakeLists.txt').readAsStringSync();
  final id = RegExp(r'set\(APPLICATION_ID "([^"]+)"\)').firstMatch(cmake)![1]!;
  final binarka = RegExp(r'set\(BINARY_NAME "([^"]+)"\)')
      .firstMatch(cmake)![1]!;
  final desktop = File('linux/paczka/$id.desktop').readAsLinesSync();

  test('plik .desktop pasuje do APPLICATION_ID i BINARY_NAME', () {
    expect(wpis(desktop, 'StartupWMClass'), id);
    expect(wpis(desktop, 'Icon'), id);
    expect(wpis(desktop, 'Exec'), binarka);
  });

  test('nazwa w menu to tytuł aplikacji z ARB', () {
    String tytul(String jezyk) {
      final arb = jsonDecode(
        File('lib/l10n/app_$jezyk.arb').readAsStringSync(),
      ) as Map<String, Object?>;
      return arb['tytulAplikacji']! as String;
    }

    expect(wpis(desktop, 'Name'), tytul('en'));
    expect(wpis(desktop, 'Name[pl]'), tytul('pl'));
  });

  test('manifest Flatpaka ma ten sam identyfikator', () {
    final manifest = File('linux/paczka/$id.yml').readAsLinesSync();
    expect(manifest.first, 'app-id: $id');
  });
}
