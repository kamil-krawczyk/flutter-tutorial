import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_6/adres.dart';
import 'package:jezyki_i_motywy/m1_6/cwiczenie_jezyk_startowy.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('ćwiczenie 1: /en-US/dziennik?od=2026 w polskiej przeglądarce', () {
    final przegladarka = [const Locale('pl', 'PL')];
    final cel = przekierowanieJezyka(
      Uri.parse('/en-US/dziennik?od=2026'),
      jezykDomyslny(przegladarka),
    );
    expect(cel, '/en/dziennik?od=2026');
    expect(
      jezykZRegionem(jezykZAdresu(Uri.parse(cel!)), przegladarka),
      const Locale('en'),
    );
  });

  group('ćwiczenie 3: jezykStartowy', () {
    final przegladarka = [const Locale('en', 'GB')];
    test('zapisany wybór wygrywa z przeglądarką', () {
      expect(jezykStartowy('ar', przegladarka), 'ar');
    });
    test('brak zapisu, „system” albo nieznany kod: przeglądarka', () {
      expect(jezykStartowy(null, przegladarka), 'en');
      expect(jezykStartowy('system', przegladarka), 'en');
      expect(jezykStartowy('de', przegladarka), 'en');
    });
  });
}
