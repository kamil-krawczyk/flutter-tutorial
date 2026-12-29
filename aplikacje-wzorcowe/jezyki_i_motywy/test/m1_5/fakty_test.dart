import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:intl/intl.dart' as intl show TextDirection;
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:jezyki_i_motywy/m1_5/izolacja.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_4/pomocnicze.dart' as m1_4;

/// Forma liczby mnogiej, którą intl wybiera dla [n] w języku [jezyk].
String forma(num n, String jezyk) => Intl.pluralLogic(
  n,
  locale: jezyk,
  zero: 'zero',
  one: 'one',
  two: 'two',
  few: 'few',
  many: 'many',
  other: 'other',
);

/// Poziome położenie znaku o indeksie [i] po ułożeniu [tekst] w akapicie
/// o kierunku [kierunek].
double x(String tekst, int i, TextDirection kierunek) {
  final malarz = TextPainter(
    text: TextSpan(text: tekst),
    textDirection: kierunek,
  )..layout();
  final pudelka = malarz.getBoxesForSelection(
    TextSelection(baseOffset: i, extentOffset: i + 1),
  );
  malarz.dispose();
  return pudelka.first.left;
}

void main() {
  setUpAll(initializeDateFormatting);

  group('arabska liczba mnoga w intl', () {
    test('sześć kategorii, liczonych od reszty z dzielenia przez 100', () {
      expect(
        {
          for (final n in [0, 1, 2, 3, 10, 11, 99, 100, 101, 102, 103, 111])
            n: forma(n, 'ar'),
        },
        {
          0: 'zero',
          1: 'one',
          2: 'two',
          3: 'few',
          10: 'few',
          11: 'many',
          99: 'many',
          100: 'other',
          101: 'other',
          102: 'other',
          103: 'few',
          111: 'many',
        },
      );
    });
    test('ułamek: other', () {
      expect(forma(1.5, 'ar'), 'other');
    });
    test('wygenerowane AppLocalizationsAr', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      expect(ar.arbCzasPracy(2), 'تم تسجيل ساعتَي عمل');
      expect(ar.arbCzasPracy(1.5), 'تم تسجيل 1.5 ساعة عمل');
      expect(ar.arbDodalZadania('Olek', 'meski', 1), 'أضاف Olek مهمة واحدة');
    });
  });

  group('cyfry w samym intl (initializeDateFormatting)', () {
    final data = DateTime(2026, 12, 24);
    test('ar: cyfry łacińskie, ar_EG: arabskie wschodnie', () {
      expect(
        NumberFormat.decimalPattern('ar').format(1234567.89),
        '1,234,567.89',
      );
      expect(
        NumberFormat.decimalPattern('ar_EG').format(1234567.89),
        '١٬٢٣٤٬٥٦٧٫٨٩',
      );
      expect(DateFormat.yMMMMd('ar').format(data), '24 ديسمبر 2026');
      expect(DateFormat.yMMMMd('ar_EG').format(data), '٢٤ ديسمبر ٢٠٢٦');
    });
    test('ar_SA: brak danych w intl, więc jak ar', () {
      expect(
        NumberFormat.decimalPattern('ar_SA').format(1234567.89),
        '1,234,567.89',
      );
    });
    test('znaki kierunku w formatach ar', () {
      expect(NumberFormat.percentPattern('ar').format(0.25), '25\u200e%\u200e');
      expect(DateFormat.yMd('ar').format(data), '24\u200f/12\u200f/2026');
    });
  });

  group('bidi', () {
    const zdanie = 'أغلقت Ala المشروع ';
    const rtl = TextDirection.rtl;
    test('C++ wprost: plusy po lewej stronie C', () {
      const tekst = '${zdanie}C++';
      final c = tekst.indexOf('C');
      expect(x(tekst, c + 1, rtl), lessThan(x(tekst, c, rtl)));
    });
    test('C++ w izolacji: plusy po prawej stronie C', () {
      final tekst = '$zdanie${izoluj('C++')}';
      final c = tekst.indexOf('C');
      expect(x(tekst, c + 1, rtl), greaterThan(x(tekst, c, rtl)));
    });
    test('BidiFormatter z intl: osadzenie LRE…PDF i znak RLM', () {
      final opakowane = BidiFormatter.RTL().wrapWithUnicode('C++');
      expect(opakowane, '\u202aC++\u202c\u200f');
      final tekst = '$zdanie$opakowane';
      final c = tekst.indexOf('C');
      expect(x(tekst, c + 1, rtl), greaterThan(x(tekst, c, rtl)));
    });
    test('Ala! w akapicie od prawej do lewej: wykrzyknik z lewej', () {
      expect(x('Ala!', 3, rtl), lessThan(x('Ala!', 0, rtl)));
    });
    test('Bidi: kierunek tekstu i języka', () {
      expect(Bidi.isRtlLanguage('ar'), isTrue);
      expect(Bidi.isRtlLanguage('pl'), isFalse);
      expect(Bidi.estimateDirectionOfText('C++'), intl.TextDirection.LTR);
      expect(
        Bidi.estimateDirectionOfText('أغلقت Ala المشروع'),
        intl.TextDirection.RTL,
      );
    });
  });

  testWidgets('po initializeDateFormatting: Material z cyframi łacińskimi', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('ar')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      const AplikacjaPrzykladu(ekran: Scaffold(body: Text('x'))),
    );
    final kontekst = tester.element(find.text('x'));
    final material = MaterialLocalizations.of(kontekst);
    expect(Directionality.of(kontekst), TextDirection.rtl);
    expect(
      material.formatCompactDate(DateTime(2026, 12, 24)),
      '24\u200f/12\u200f/2026',
    );
    expect(
      material.formatTimeOfDay(const TimeOfDay(hour: 15, minute: 30)),
      '3:30 م',
    );
  });

  testWidgets('podgląd z modułu 1.4: arabski od prawej w polskim ekranie', (
    tester,
  ) async {
    await m1_4.uruchom(tester, [const Locale('pl')]);
    final zdarzenie = find.text('أضافت Ala 3 مهام');
    expect(zdarzenie, findsOneWidget);
    expect(Directionality.of(tester.element(zdarzenie)), TextDirection.rtl);
    expect(
      Directionality.of(tester.element(find.text('Język aplikacji'))),
      TextDirection.ltr,
    );
    expect(find.text('arabski'), findsOneWidget);
    expect(find.text('العربية'), findsOneWidget);
  });
}
