import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_8/paczka_tekstow.dart';
import 'package:jezyki_i_motywy/m1_8/zdalne_lokalizacje.dart';

/// Paczka z [teksty] sprawdzona tak jak w aplikacji.
PaczkaTekstow paczka(
  Map<String, Object?> teksty, {
  int format = formatPaczki,
  String jezyk = 'pl',
}) => PaczkaTekstow.zJson(
  jsonEncode({'format': format, 'jezyk': jezyk, 'wersja': 1, 'teksty': teksty}),
  jezyk: 'pl',
  parametry: parametryTekstow,
  zrodlo: ZrodloPaczki.serwer,
);

void main() {
  test('dobry tekst z argumentami', () {
    final p = paczka({'serwerPochodzenie': '{klucz} ({zrodlo})'});
    expect(p.ma('serwerPochodzenie'), isTrue);
    expect(
      p.tekst('serwerPochodzenie', {'klucz': 'k', 'zrodlo': 'serwer'}),
      'k (serwer)',
    );
    expect(p.tekst('serwerTytul', const {}), isNull);
    expect(p.odrzucone, isEmpty);
  });

  test('odrzucone teksty i powody', () {
    final p = paczka({
      'nieznanyKlucz': 'x',
      'arbOstatniaZmiana': 'Zmiana: {kiedy}',
      'serwerTytul': 42,
      'serwerPowitanie': 'Witaj {kto',
      'arbZamknalProjekt': '{kto} zamknął projekt {nazwa}',
      'serwerOdrzucone': '{liczba, plural, one{jeden}}',
      'procesBrakuje': 'Brakuje {liczba, number}',
      'procesTytul': 'x' * (najdluzszyTekst + 1),
    });
    expect(p.odrzucone, {
      'nieznanyKlucz': 'klucz nieznany albo nie do nadpisania',
      'arbOstatniaZmiana': 'klucz nieznany albo nie do nadpisania',
      'serwerTytul': 'wartość nie jest tekstem',
      'serwerPowitanie': 'błąd składni: brak „}”',
      'arbZamknalProjekt': 'nieznane argumenty: nazwa',
      'serwerOdrzucone': 'plural {liczba} bez other',
      'procesBrakuje': 'format, którego MessageFormat nie obsługuje: liczba',
      'procesTytul': 'tekst za długi',
    });
  });

  test('cała paczka odrzucona: FormatException', () {
    expect(() => paczka({}, format: 2), throwsFormatException);
    expect(() => paczka({}, jezyk: 'en'), throwsFormatException);
    expect(
      () => PaczkaTekstow.zJson(
        '{"teksty": {}}',
        jezyk: 'pl',
        parametry: parametryTekstow,
        zrodlo: ZrodloPaczki.serwer,
      ),
      throwsFormatException,
    );
    expect(
      () => PaczkaTekstow.zJson(
        'to nie JSON',
        jezyk: 'pl',
        parametry: parametryTekstow,
        zrodlo: ZrodloPaczki.serwer,
      ),
      throwsFormatException,
    );
  });

  test('przykładowe paczki z serwer_tekstow/v1', () {
    for (final jezyk in ['pl', 'en']) {
      final p = PaczkaTekstow.zJson(
        File('serwer_tekstow/v1/$jezyk.json').readAsStringSync(),
        jezyk: jezyk,
        parametry: parametryTekstow,
        zrodlo: ZrodloPaczki.serwer,
      );
      expect(p.wersja, 3);
      expect(p.odrzucone.keys, ['arbZamknalProjekt', 'serwerNowyEkran']);
      expect(p.ma('serwerPowitanie') && p.ma('arbDodalZadania'), isTrue);
    }
  });
}
