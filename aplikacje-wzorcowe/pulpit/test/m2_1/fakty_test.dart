import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m2_1/zapis.dart';

/// Root (np. w kontenerze CI) czyta plik mimo `chmod 000`, więc testy
/// braku dostępu nie mają wtedy sensu (moduł 4.3).
final jakoRoot = Process.runSync('id', ['-u']).stdout.toString().trim() == '0';

void main() {
  test('utf8.decode pomija BOM na początku', () {
    expect(utf8.decode([0xEF, 0xBB, 0xBF, 0x41]), 'A');
  });

  test('utf8.decode na bajtach Latin-2 rzuca FormatException', () {
    // „Zażółć” w ISO-8859-2: ż to 0xBF, ó to 0xF3.
    expect(() => utf8.decode([0x5A, 0x61, 0xBF, 0xF3]), throwsFormatException);
  });

  test('\\r\\n to w akapicie jeden podział linii, jak \\n', () {
    int linie(String tekst) {
      final malarz = TextPainter(
        text: TextSpan(text: tekst),
        textDirection: TextDirection.ltr,
      )..layout();
      addTearDown(malarz.dispose);
      return malarz.computeLineMetrics().length;
    }

    expect(linie('a\nb'), 2);
    expect(linie('a\r\nb'), 2);
  });

  test('rename zastępuje istniejący plik docelowy', () async {
    final katalog = await Directory.systemTemp.createTemp('rename');
    addTearDown(() => katalog.delete(recursive: true));
    final cel = File('${katalog.path}/notatka.txt')..writeAsStringSync('stary');
    final przed = cel.statSync().modified;
    final tymczasowy = File('${katalog.path}/notatka.txt.zapis')
      ..writeAsStringSync('nowy');
    await tymczasowy.rename(cel.path);
    expect(cel.readAsStringSync(), 'nowy');
    expect(tymczasowy.existsSync(), isFalse);
    expect(cel.statSync().modified.isBefore(przed), isFalse);
  });

  test('po zapisie atomowym plik ma uprawnienia pliku tymczasowego', () async {
    final katalog = await Directory.systemTemp.createTemp('uprawnienia');
    addTearDown(() => katalog.delete(recursive: true));
    final plik = File('${katalog.path}/tajne.txt')..writeAsStringSync('a');
    Process.runSync('chmod', ['600', plik.path]);
    String prawa() => (plik.statSync().mode & 0x1FF).toRadixString(8);
    expect(prawa(), '600');

    await zapiszAtomowo(plik.path, Uint8List.fromList([0x62]));
    expect(plik.readAsStringSync(), 'b');
    expect(prawa(), isNot('600')); // nowy plik: domyślne prawa (umask)
  });

  test('brak prawa do odczytu to PathAccessException', () async {
    final katalog = Directory.systemTemp.createTempSync('fakty');
    addTearDown(() => katalog.deleteSync(recursive: true));
    final plik = File('${katalog.path}/tajne.txt')..writeAsStringSync('x');
    Process.runSync('chmod', ['000', plik.path]);
    addTearDown(() => Process.runSync('chmod', ['644', plik.path]));
    await expectLater(plik.readAsBytes(), throwsA(isA<PathAccessException>()));
  }, skip: jakoRoot);
}
