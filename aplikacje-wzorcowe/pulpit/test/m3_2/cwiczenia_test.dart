import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulpit/m3_2/cwiczenie_plik.dart';
import 'package:pulpit/m3_2/statystyki.dart';

void main() {
  // Ćwiczenie 3: statystyki pliku prosto z bajtów.
  test('policzPlik liczy tak samo jak policzWC na tekście pliku', () async {
    final katalog = await Directory.systemTemp.createTemp('statystyki');
    addTearDown(() => katalog.delete(recursive: true));
    final plik = File('${katalog.path}/notatka.txt');
    await plik.writeAsString('Zażółć gęślą jaźń\npo raz drugi\n');

    expect(await policzPlik(plik.path), policzWC(await plik.readAsString()));
    expect(await policzPlik(plik.path), const Statystyki(slowa: 6, linie: 3));
  });
}
