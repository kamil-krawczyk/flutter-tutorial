import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/message_format.dart';
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Tekst z MessageFormat albo nazwa wyjątku, gdy formatowanie się nie uda.
String mf(String wzor, Map<String, Object> argumenty, {String jezyk = 'pl'}) {
  try {
    return MessageFormat(wzor, locale: jezyk).formatIgnoringPound(argumenty);
  } catch (e) {
    return 'wyjątek ${e.runtimeType}';
  }
}

void main() {
  final pl = lookupAppLocalizations(const Locale('pl'));
  // Ten sam komunikat co procesBrakuje w app_pl.arb.
  const brakuje =
      '{liczba, plural, =0{Wszystko przetłumaczone} '
      'one{Brakuje jednego tłumaczenia} few{Brakuje {liczba} tłumaczeń} '
      'many{Brakuje {liczba} tłumaczeń} other{Brakuje {liczba} tłumaczenia}}';

  group('MessageFormat a kod z gen-l10n', () {
    test('formy liczby mnogiej te same', () {
      for (final n in [0, 1, 2, 5, 12, 22, 101]) {
        expect(mf(brakuje, {'liczba': n}), pl.procesBrakuje(n));
      }
    });

    test('int: MessageFormat zawsze z separatorem tysięcy', () {
      expect(mf(brakuje, {'liczba': 1234}), 'Brakuje 1 234 tłumaczeń');
      // Bez "format" w ARB gen-l10n wstawia liczbę przez toString().
      expect(pl.procesBrakuje(1234), 'Brakuje 1234 tłumaczeń');
    });

    test('double: forma dobra, liczba przez toString()', () {
      expect(mf(brakuje, {'liczba': 1.5}), 'Brakuje 1.5 tłumaczenia');
    });

    test('daty: składni {kiedy, date, …} MessageFormat nie zna', () {
      expect(
        mf('{kiedy, date, ::yMMMd}', {'kiedy': DateTime(2026, 12, 24)}),
        'Undefined parameter - kiedy, date, ::yMMMd',
      );
      expect(
        mf('{kiedy}', {'kiedy': DateTime(2026, 12, 24)}),
        '2026-12-24 00:00:00.000',
      );
    });

    test('brak argumentu: tekst o błędzie zamiast wyjątku', () {
      expect(mf('{kto} dodała', {}), 'Undefined parameter - kto dodała');
    });

    test('apostrof przed klamrą: dosłowny tekst', () {
      expect(mf("'{x}' i {x}", {'x': 'a'}), '{x} i a');
      expect(mf("Don't {x}", {'x': 'a'}), "Don't a");
    });

    test('błąd składni: AssertionError dopiero przy formatowaniu', () {
      final komunikat = MessageFormat('{kto dodała', locale: 'pl');
      Object? blad;
      try {
        komunikat.format({'kto': 'Ala'});
      } catch (e) {
        blad = e;
      }
      expect(blad, isA<AssertionError>());
      expect(blad, isNot(isA<Exception>()));
      expect(
        '$blad',
        'Assertion failed: "There are mismatched { or } in the pattern."',
      );
      expect(mf('{n, plural, one{a}}', {'n': 1}), 'wyjątek AssertionError');
    });

    test('#: format wymaga plural, formatIgnoringPound zostawia znak', () {
      expect(
        () => MessageFormat('Zadanie #3', locale: 'pl').format({}),
        throwsA(isA<AssertionError>()),
      );
      expect(mf('Zadanie #3', {}), 'Zadanie #3');
    });
  });

  group('http: kodowanie odpowiedzi', () {
    Future<http.Response> odpowiedz(String typ) => MockClient(
      (_) async => http.Response.bytes(
        utf8.encode('Ala dodała'),
        200,
        headers: {'content-type': typ},
      ),
    ).get(Uri.parse('http://localhost/pl.json'));

    test('application/json bez charset: UTF-8', () async {
      expect((await odpowiedz('application/json')).body, 'Ala dodała');
    });

    test('text/plain bez charset: Latin-1', () async {
      final r = await odpowiedz('text/plain');
      expect(r.body, 'Ala dodaÅ\u0082a');
      expect(utf8.decode(r.bodyBytes), 'Ala dodała');
    });
  });
}
