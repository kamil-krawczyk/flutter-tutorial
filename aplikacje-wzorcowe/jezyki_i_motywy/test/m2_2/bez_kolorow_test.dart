import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Pliki, w których kolory się definiuje: tu wolno je zapisać.
const definicje = {
  'lib/wspolne/motyw.dart',
  'lib/wspolne/tokeny.dart',
  'lib/m2_4/paleta.dart',
};

/// Kolor zapisany w kodzie: Colors.x, Color(0x…), Color.fromARGB(…).
final kolorNaSztywno = RegExp(r'\bColors\.\w+|\bColor(\.from\w+)?\(');

void main() {
  test('w lib/ nie ma kolorów na sztywno poza definicjami motywu', () {
    final uwagi = <String>[];
    for (final plik in Directory('lib').listSync(recursive: true)) {
      final sciezka = plik.path;
      if (plik is! File || !sciezka.endsWith('.dart')) continue;
      if (definicje.contains(sciezka) || sciezka.startsWith('lib/l10n/')) {
        continue;
      }
      final linie = plik.readAsLinesSync();
      for (var i = 0; i < linie.length; i++) {
        final linia = linie[i].trim();
        if (linia.startsWith('//')) continue; // komentarze
        if (kolorNaSztywno.hasMatch(linia)) {
          uwagi.add('$sciezka:${i + 1}: $linia');
        }
      }
    }
    expect(uwagi, isEmpty);
  });
}
