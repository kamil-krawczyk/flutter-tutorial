import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_6/adres.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('jezykZAdresu', () {
    test('pierwszy segment, jeśli to znany kod języka', () {
      expect(jezykZAdresu(Uri.parse('/pl/dziennik')), 'pl');
      expect(jezykZAdresu(Uri.parse('/ar')), 'ar');
      expect(jezykZAdresu(Uri.parse('/de/dziennik')), isNull);
      expect(jezykZAdresu(Uri.parse('/en-GB')), isNull);
      expect(jezykZAdresu(Uri.parse('/')), isNull);
    });
  });

  group('przekierowanieJezyka', () {
    String? p(String adres) => przekierowanieJezyka(Uri.parse(adres), 'pl');

    test('adres z językiem zostaje', () {
      expect(p('/en/dziennik'), isNull);
      expect(p('/pl'), isNull);
    });
    test('pusty adres: język domyślny', () {
      expect(p('/'), '/pl');
      expect(p(''), '/pl');
    });
    test('adres bez języka: język dopisany na początku', () {
      expect(p('/dziennik'), '/pl/dziennik');
      expect(p('/dziennik?od=2026'), '/pl/dziennik?od=2026');
    });
    test('znacznik języka: sam kod albo domyślny', () {
      expect(p('/en-GB/dziennik'), '/en/dziennik');
      expect(p('/AR'), '/ar');
      expect(p('/de/dziennik'), '/pl/dziennik');
      expect(p('/zh_Hant'), '/pl');
    });
  });

  test('adresWJezyku zmienia tylko pierwszy segment', () {
    expect(
      adresWJezyku(Uri.parse('/pl/dziennik?x=1'), 'en'),
      '/en/dziennik?x=1',
    );
    expect(adresWJezyku(Uri.parse('/pl'), 'ar'), '/ar');
  });

  group('jezykDomyslny', () {
    test('pierwszy znany język przeglądarki', () {
      expect(
        jezykDomyslny([const Locale('de'), const Locale('pl', 'PL')]),
        'pl',
      );
    });
    test('żaden znany: język zapasowy en', () {
      expect(jezykDomyslny([const Locale('de')]), 'en');
      expect(jezykDomyslny(const []), 'en');
    });
  });

  test('jezykZRegionem bierze region z listy przeglądarki', () {
    final przegladarka = [const Locale('en', 'GB'), const Locale('pl', 'PL')];
    expect(jezykZRegionem('en', przegladarka), const Locale('en', 'GB'));
    expect(jezykZRegionem('ar', przegladarka), const Locale('ar'));
    expect(jezykZRegionem(null, przegladarka), isNull);
  });
}
