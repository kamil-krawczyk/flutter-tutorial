import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:jezyki_i_motywy/m1_2/dziennik.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // Bez MaterialApp nikt nie wczyta danych intl o datach.
  setUpAll(initializeDateFormatting);

  final pl = lookupAppLocalizations(const Locale('pl'));
  final en = lookupAppLocalizations(const Locale('en'));

  group('select z zagnieżdżonym plural', () {
    test('pl: rodzaj i liczba', () {
      expect(pl.arbDodalZadania('Ala', 'zenski', 3), 'Ala dodała 3 zadania');
      expect(
        pl.arbDodalZadania('Olek', 'meski', 1),
        'Olek dodał jedno zadanie',
      );
      expect(pl.arbDodalZadania('', 'nieznany', 5), 'Ktoś dodał 5 zadań');
      expect(pl.arbDodalZadania('Ala', 'zenski', 22), 'Ala dodała 22 zadania');
      expect(pl.arbDodalZadania('Ala', 'zenski', 21), 'Ala dodała 21 zadań');
      expect(
        pl.arbDodalZadania('Ala', 'zenski', 1234),
        'Ala dodała 1 234 zadania',
      );
    });

    test('en: select tylko dla nieznanego autora', () {
      expect(en.arbDodalZadania('Ala', 'zenski', 3), 'Ala added 3 tasks');
      expect(en.arbDodalZadania('Olek', 'meski', 1), 'Olek added a task');
      expect(en.arbDodalZadania('', 'nieznany', 5), 'Someone added 5 tasks');
      expect(
        en.arbDodalZadania('Ala', 'zenski', 1234),
        'Ala added 1,234 tasks',
      );
    });

    test('wartość spoza listy po cichu trafia do other', () {
      expect(pl.arbDodalZadania('Ala', 'kobieta', 3), 'Ktoś dodał 3 zadania');
      expect(en.arbDodalZadania('Ala', 'kobieta', 3), 'Ala added 3 tasks');
    });

    test('enum: name daje dokładnie klucz z ARB', () {
      expect(Rodzaj.values.map((r) => r.name), ['zenski', 'meski', 'nieznany']);
    });

    test('select bez plural', () {
      expect(
        pl.arbZamknalProjekt('Olek', 'meski', 'Aplikacja'),
        'Olek zamknął projekt Aplikacja',
      );
      expect(
        en.arbZamknalProjekt('', 'nieznany', 'Strona'),
        'Someone closed the Strona project',
      );
    });
  });

  group('liczby ułamkowe w plural', () {
    test('pl: ułamek to other, 1.0 i 2.0 jak liczby całkowite', () {
      expect(pl.arbCzasPracy(1), 'Zarejestrowano 1 godzinę pracy');
      expect(pl.arbCzasPracy(1.0), 'Zarejestrowano 1 godzinę pracy');
      expect(pl.arbCzasPracy(1.5), 'Zarejestrowano 1,5 godziny pracy');
      expect(pl.arbCzasPracy(2.0), 'Zarejestrowano 2 godziny pracy');
      expect(pl.arbCzasPracy(5), 'Zarejestrowano 5 godzin pracy');
      expect(pl.arbCzasPracy(22.5), 'Zarejestrowano 22,5 godziny pracy');
      expect(pl.arbCzasPracy(0.5), 'Zarejestrowano 0,5 godziny pracy');
    });

    test('en: 1 to one, 1.5 to other', () {
      expect(en.arbCzasPracy(1), 'Logged 1 hour of work');
      expect(en.arbCzasPracy(1.5), 'Logged 1.5 hours of work');
    });
  });

  group('parametry z formatem', () {
    final chwila = DateTime(2026, 12, 24, 15, 30);

    test('DateTime z formatem yMMMd+jm', () {
      expect(
        pl.arbOstatniaZmiana(chwila),
        'Ostatnia zmiana: 24 gru 2026 15:30',
      );
      // Między 3:30 a PM stoi wąska twarda spacja U+202F.
      expect(en.arbOstatniaZmiana(chwila), 'Last change: Dec 24, 2026 3:30 PM');
    });

    test('compactSimpleCurrency z name: PLN', () {
      expect(pl.arbBudzet(1250000), 'Budżet projektu: 1,25 mln zł');
      expect(pl.arbBudzet(12500), 'Budżet projektu: 12,5 tys. zł');
      expect(en.arbBudzet(1250000), 'Project budget: zł1.25M');
    });
  });
}
