import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final pl = lookupAppLocalizations(const Locale('pl'));
  final en = lookupAppLocalizations(const Locale('en'));

  test('ćwiczenie 1: czas pracy i wielka litera w rodzaju', () {
    expect(pl.arbCzasPracy(0), 'Zarejestrowano 0 godzin pracy');
    expect(pl.arbCzasPracy(0.5), 'Zarejestrowano 0,5 godziny pracy');
    expect(pl.arbCzasPracy(1.0), 'Zarejestrowano 1 godzinę pracy');
    expect(pl.arbCzasPracy(21), 'Zarejestrowano 21 godzin pracy');
    expect(pl.arbCzasPracy(22.5), 'Zarejestrowano 22,5 godziny pracy');
    expect(pl.arbDodalZadania('Ala', 'Zenski', 2), 'Ktoś dodał 2 zadania');
  });

  test('ćwiczenie 3: dopełniacz po „z”', () {
    expect(pl.arbUkonczono(0, 1), 'Ukończono 0 z 1 zadania');
    expect(pl.arbUkonczono(1, 2), 'Ukończono 1 z 2 zadań');
    expect(pl.arbUkonczono(3, 5), 'Ukończono 3 z 5 zadań');
    expect(pl.arbUkonczono(20, 22), 'Ukończono 20 z 22 zadań');
    expect(pl.arbUkonczono(1, 21), 'Ukończono 1 z 21 zadań');
    expect(en.arbUkonczono(0, 1), 'Completed 0 of 1 task');
    expect(en.arbUkonczono(3, 5), 'Completed 3 of 5 tasks');
  });
}
