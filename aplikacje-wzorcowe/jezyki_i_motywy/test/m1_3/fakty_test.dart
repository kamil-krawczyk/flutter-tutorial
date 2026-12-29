import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:jezyki_i_motywy/m1_3/czas_wzgledny.dart';
import 'package:jezyki_i_motywy/m1_3/formaty.dart';
import 'package:jezyki_i_motywy/m1_3/sortowanie.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(initializeDateFormatting);

  final wigilia = DateTime(2026, 12, 24, 15, 30);

  group('język formatów', () {
    test('localeName wygenerowanej klasy nie ma regionu', () {
      final l10n = lookupAppLocalizations(const Locale('en', 'GB'));
      expect(l10n.localeName, 'en');
    });

    test('ten sam szkielet, trzy regiony angielskiego', () {
      expect(DateFormat.yMMMd('en').format(wigilia), 'Dec 24, 2026');
      expect(DateFormat.yMMMd('en_GB').format(wigilia), '24 Dec 2026');
      // Regionu PL intl nie zna dla angielskiego: zostaje en.
      expect(DateFormat.yMMMd('en_PL').format(wigilia), 'Dec 24, 2026');
      expect(DateFormat.yMMMd('pl_PL').format(wigilia), '24 gru 2026');
    });
  });

  group('daty po polsku', () {
    test('mianownik w nazwie miesiąca, dopełniacz w dacie', () {
      expect(DateFormat.LLLL('pl').format(wigilia), 'grudzień');
      expect(DateFormat.yMMMM('pl').format(wigilia), 'grudzień 2026');
      expect(DateFormat.MMMMd('pl').format(wigilia), '24 grudnia');
      expect(DateFormat('d MMMM', 'pl').format(wigilia), '24 grudnia');
    });

    test('toBeginningOfSentenceCase: wielka litera i tureckie i', () {
      expect(toBeginningOfSentenceCase('grudzień 2026', 'pl'), 'Grudzień 2026');
      expect(toBeginningOfSentenceCase('istanbul', 'tr'), 'İstanbul');
      expect(toBeginningOfSentenceCase('istanbul', 'en'), 'Istanbul');
    });

    test('godziny: jm według języka, Hm zawsze 24 h', () {
      expect(DateFormat.jm('pl').format(wigilia), '15:30');
      expect(DateFormat.jm('en').format(wigilia), '3:30 PM');
      expect(DateFormat.jm('en_GB').format(wigilia), '15:30');
      expect(DateFormat.Hm('en').format(wigilia), '15:30');
    });
  });

  group('strefy czasowe', () {
    test('DateFormat formatuje pola DateTime w UTC bez zamiany', () {
      final utc = DateTime.parse('2026-12-24T14:30:00Z');
      expect(utc.isUtc, isTrue);
      expect(DateFormat.Hm('pl').format(utc), '14:30');
      expect(utc.toLocal().isUtc, isFalse);
    });

    test(
      'Warszawa: lokalna doba przed zmianą czasu ma 23 godziny',
      () {
        final doba = DateTime(2026, 3, 30).difference(DateTime(2026, 3, 29));
        expect(doba, const Duration(hours: 23));
        expect(doba.inDays, 0);
      },
      skip: DateTime(2026, 3, 30).timeZoneName == 'CEST'
          ? false
          : 'tylko w strefie Europe/Warsaw (TZ=Europe/Warsaw)',
    );
  });

  group('czas względny', () {
    final pl = lookupAppLocalizations(const Locale('pl'));
    final en = lookupAppLocalizations(const Locale('en'));

    test('chwile z ekranu po polsku i po angielsku', () {
      expect(
        [for (final c in chwilePrzykladowe) czasWzgledny(c, teraz, pl, 'pl')],
        [
          'przed chwilą',
          '5 minut temu',
          '2 godziny temu',
          'wczoraj',
          '3 dni temu',
          '10 gru 2026',
        ],
      );
      expect(
        [for (final c in chwilePrzykladowe) czasWzgledny(c, teraz, en, 'en')],
        [
          'just now',
          '5 minutes ago',
          '2 hours ago',
          'yesterday',
          '3 days ago',
          'Dec 10, 2026',
        ],
      );
    });

    test('liczba mnoga minut i godzin', () {
      String minut(int n) =>
          czasWzgledny(teraz.subtract(Duration(minutes: n)), teraz, pl, 'pl');
      expect(minut(1), 'minutę temu');
      expect(minut(2), '2 minuty temu');
      expect(minut(22), '22 minuty temu');
      expect(minut(25), '25 minut temu');
      expect(
        czasWzgledny(DateTime(2026, 12, 24, 14), teraz, pl, 'pl'),
        'godzinę temu',
      );
    });

    test(
      'wczoraj liczy się w dniach kalendarzowych, także przy zmianie czasu',
      () {
        // 1:00 w nocy, zdarzenie z 23:00 poprzedniego dnia: 2 godziny temu,
        // ale to już wczoraj.
        expect(
          czasWzgledny(
            DateTime(2026, 3, 29, 23),
            DateTime(2026, 3, 30, 1),
            pl,
            'pl',
          ),
          'wczoraj',
        );
      },
    );

    test('chwila w UTC jest najpierw zamieniana na czas lokalny', () {
      final kiedy = teraz.subtract(const Duration(minutes: 5)).toUtc();
      expect(czasWzgledny(kiedy, teraz, pl, 'pl'), '5 minut temu');
    });
  });

  group('liczby i kwoty', () {
    test('procent i liczba skrócona', () {
      expect(NumberFormat.percentPattern('pl').format(0.256), '26%');
      expect(
        NumberFormat.decimalPercentPattern(
          locale: 'pl',
          decimalDigits: 1,
        ).format(0.256),
        '25,6%',
      );
      expect(NumberFormat.compact(locale: 'pl').format(1234), '1,23 tys.');
      expect(
        NumberFormat.compactLong(locale: 'pl').format(1234),
        '1,23 tysiąca',
      );
      expect(NumberFormat.compact(locale: 'en').format(1234), '1.23K');
      expect(NumberFormat.compact(locale: 'en_GB').format(1234), '1.23k');
    });

    test('currency pokazuje kod, simpleCurrency symbol', () {
      expect(
        NumberFormat.currency(locale: 'pl', name: 'PLN').format(1234.5),
        '1 234,50 PLN',
      );
      expect(
        NumberFormat.simpleCurrency(locale: 'pl', name: 'PLN').format(1234.5),
        '1 234,50 zł',
      );
      expect(
        NumberFormat.simpleCurrency(locale: 'en', name: 'EUR').format(1234.5),
        '€1,234.50',
      );
      expect(
        NumberFormat.simpleCurrency(locale: 'pl', name: 'EUR').format(1234.5),
        '1 234,50 €',
      );
    });

    test('simpleCurrency bez name: waluta z regionu', () {
      expect(NumberFormat.simpleCurrency(locale: 'pl').format(1), '1,00 zł');
      expect(NumberFormat.simpleCurrency(locale: 'en').format(1), r'$1.00');
      expect(NumberFormat.simpleCurrency(locale: 'en_GB').format(1), '£1.00');
    });

    test('decimalDigits: jen bez groszy', () {
      expect(
        NumberFormat.simpleCurrency(locale: 'pl', name: 'JPY').format(1234),
        '1 234 ¥',
      );
    });
  });

  group('tekst', () {
    test('compareTo porównuje kody znaków', () {
      expect([...imionaPrzykladowe]..sort(), [
        'Anna',
        'Lena',
        'Szymon',
        'Zenon',
        'Łucja',
        'Ścibor',
        'Żaneta',
      ]);
      expect('ala'.compareTo('Zenon') > 0, isTrue);
    });

    test('porownajPoPolsku: polski alfabet, wielka przed małą', () {
      expect([...imionaPrzykladowe]..sort(porownajPoPolsku), [
        'Anna',
        'Lena',
        'Łucja',
        'Szymon',
        'Ścibor',
        'Zenon',
        'Żaneta',
      ]);
      expect(['ala', 'Zenon', 'Ala', 'Ćma', 'Cyryl']..sort(porownajPoPolsku), [
        'Ala',
        'ala',
        'Cyryl',
        'Ćma',
        'Zenon',
      ]);
    });

    test('toUpperCase w maszynie wirtualnej Darta', () {
      expect('Łódź'.toUpperCase(), 'ŁÓDŹ');
      expect('straße'.toUpperCase(), 'STRAßE');
      expect('istanbul'.toUpperCase(), 'ISTANBUL');
    });
  });

  group('Intl.defaultLocale', () {
    test('Flutter go nie ustawia: bez języka intl mówi po angielsku', () {
      expect(Intl.defaultLocale, isNull);
      expect(DateFormat.yMMMMd().format(wigilia), 'December 24, 2026');
      // Pierwsze formatowanie bez języka zapisuje systemLocale intl.
      expect(Intl.defaultLocale, 'en_US');
    });

    test('Intl.withLocale ustawia język tylko na czas wywołania', () {
      final wynik = Intl.withLocale(
        'pl',
        () => DateFormat.yMMMMd().format(wigilia),
      );
      expect(wynik, '24 grudnia 2026');
      expect(Intl.defaultLocale, 'en_US');
    });
  });
}
