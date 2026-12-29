// plik: test/m3_1/cwiczenia_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulpit/m1_2/notatnik.dart';
import 'package:pulpit/m2_1/ostatnie.dart';
import 'package:pulpit/m2_1/pliki_notatnika.dart';
import 'package:pulpit/m3_1/zakladki.dart';

import 'atrapa_zakladek.dart';

void main() {
  // Ćwiczenie 2: plik przeniesiony między uruchomieniami.
  test('przeniesiony plik: nowa ścieżka na liście i w zakładkach', () async {
    final katalog = await Directory.systemTemp.createTemp('przeniesiony');
    addTearDown(() => katalog.delete(recursive: true));
    final stara = '${katalog.path}/lista.txt';
    final nowa = '${katalog.path}/zakupy.txt';
    await File(stara).writeAsString('mleko\n');

    final pierwszy = await kontenerZakladek(AtrapaZakladek());
    await pierwszy.read(plikiNotatnikaProvider).wczytaj(stara);
    await File(stara).rename(nowa);

    final api = AtrapaZakladek(przeniesiony: nowa);
    final drugi = await kontenerZakladek(api);
    await drugi.read(plikiNotatnikaProvider).otworzOstatni(l10n, stara);

    expect(drugi.read(notatnikProvider).biezaca?.sciezka, nowa);
    expect(drugi.read(ostatnioOtwieraneProvider), [nowa]);
    expect(drugi.read(zakladkiPlikowProvider).keys, [nowa]);
    expect(api.utworzone, [nowa]); // nieaktualna: zakładka od nowa
  });
}
