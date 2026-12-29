import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/pulpit/okno.dart';

void main() {
  test('stan okna: zapis i odczyt', () {
    const stan = (
      obszar: Rect.fromLTWH(120, 80, 1100, 760.5),
      zmaksymalizowane: true,
    );
    expect(doZapisu(stan), ['120.0', '80.0', '1100.0', '760.5', '1']);
    expect(zZapisu(doZapisu(stan)), stan);
  });

  test('stan okna: brak albo uszkodzony zapis to null', () {
    expect(zZapisu(null), isNull);
    // Zapis z desktop 1.1 (cztery liczby) albo cudzy: start jak bez zapisu.
    expect(zZapisu(['0', '0', '800', '600']), isNull);
    expect(zZapisu(['0', '0', 'szeroko', '600', '0']), isNull);
    expect(zZapisu(['0', '0', '0', '600', '0']), isNull);
  });
}
