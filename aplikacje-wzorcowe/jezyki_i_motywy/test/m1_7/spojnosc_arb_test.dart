import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_7/spojnosc_arb.dart';

/// Szablon i tłumaczenie z przykładowymi błędami, których gen-l10n nie
/// zgłasza.
final szablon = PlikArb('app_pl.arb', {
  '@@locale': 'pl',
  'zadania':
      '{liczba, plural, one{{liczba} zadanie} few{{liczba} zadania} '
      'many{{liczba} zadań} other{{liczba} zadania}}',
  '@zadania': {'description': 'Liczba zadań'},
  'dodal': '{rodzaj, select, zenski{{kto} dodała} other{{kto} dodał}}',
  '@dodal': {
    'description': 'Kto dodał',
    'placeholders': {
      'kto': {'type': 'String'},
      'rodzaj': {
        'type': 'String',
        'x-wartosci': ['zenski', 'meski'],
      },
    },
  },
  'zapisz': 'Zapisz',
});

final tlumaczenie = PlikArb('app_ar.arb', {
  '@@locale': 'ar',
  'zadania':
      '{liczba, plural, zero{لا مهام} one{مهمة} few{{liczb} مهام} '
      'many{{liczba} مهمة} other{{liczba} مهمة}}',
  'dodal': '{rodzaj, select, zenksi{أضافت {kto}} other{أضاف {kto}}}',
  'zapsz': 'حفظ',
});

void main() {
  test('rozbiór komunikatu: argumenty i rozgałęzienia', () {
    final r = rozbierz(
      '{rodzaj, select, zenski{{kto} dodała {n, plural, one{zadanie} '
      'other{{n} zadań}}} other{Ktoś: {kiedy, date, ::yMMMd}}}',
    );
    expect(r.argumenty, {'rodzaj', 'kto', 'n', 'kiedy'});
    // Najpierw wewnętrzny plural, potem select, który go zawiera.
    expect(r.wybory.map((w) => w.argument), ['n', 'rodzaj']);
    expect(r.wybory.map((w) => w.przypadki), [
      {'one', 'other'},
      {'zenski', 'other'},
    ]);
    expect(() => rozbierz('{liczba, plural, one{x}'), throwsFormatException);
  });

  test('formy liczby mnogiej z intl', () {
    expect(formyLiczbyMnogiej('en'), {'one', 'other'});
    expect(formyLiczbyMnogiej('pl'), {'one', 'few', 'many', 'other'});
    expect(formyLiczbyMnogiej('ar'), {
      'zero', 'one', 'two', 'few', 'many', 'other', //
    });
  });

  test('uwagi dla szablonu i tłumaczenia', () {
    expect(sprawdzSpojnosc(szablon, [tlumaczenie]).map((u) => '$u'), [
      'app_pl.arb: zapisz: brak opisu dla tłumacza',
      'app_ar.arb: zapisz: brak tłumaczenia',
      'app_ar.arb: zadania: argument {liczb} spoza szablonu',
      'app_ar.arb: zadania: plural {liczba}: brak form two',
      'app_ar.arb: dodal: select {rodzaj}: nieznane wartości zenksi',
      'app_ar.arb: zapsz: klucza nie ma w szablonie',
    ]);
  });

  test('nieużywane klucze', () {
    final uwagi = nieuzywaneKlucze(szablon, [
      'Text(l10n.zadania(3))',
      'final t = context.l10n\n    .dodal(ala, "zenski");',
    ]);
    expect(uwagi.map((u) => u.klucz), ['zapisz']);
  });

  test('pliki ARB projektu są spójne', () {
    final pliki = [
      for (final jezyk in ['pl', 'en', 'ar'])
        PlikArb.zTekstu(
          'app_$jezyk.arb',
          File('lib/l10n/app_$jezyk.arb').readAsStringSync(),
        ),
    ];
    expect(sprawdzSpojnosc(pliki.first, pliki.skip(1)), isEmpty);
  });
}
