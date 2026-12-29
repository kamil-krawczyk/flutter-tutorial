import 'package:flutter_test/flutter_test.dart';
import 'package:pulpit/l10n/app_localizations_pl.dart';
import 'package:pulpit/m2_3/cwiczenie_ostatnie.dart';

void main() {
  final l10n = AppLocalizationsPl();
  void nic() {}

  test('ćwiczenie 1: bez ostatnich plików menu się nie zmienia', () {
    final menu = menuZOstatnimi(
      l10n,
      pokaz: nic,
      nowa: nic,
      zakoncz: nic,
      ostatnie: const [],
    );
    expect(
      [for (final p in menu) p?.etykieta],
      ['Pokaż notatnik', 'Nowa notatka', null, 'Zakończ Notatnik'],
    );
  });

  test('ćwiczenie 1: najwyżej trzy ostatnie pliki między kreskami', () {
    final otwarte = <String>[];
    final menu = menuZOstatnimi(
      l10n,
      pokaz: nic,
      nowa: nic,
      zakoncz: nic,
      ostatnie: [
        for (final nazwa in ['a.txt', 'b.md', 'c.txt', 'd.txt'])
          (nazwa: nazwa, otworz: () => otwarte.add(nazwa)),
      ],
    );
    expect(
      [for (final p in menu) p?.etykieta],
      [
        'Pokaż notatnik',
        'Nowa notatka',
        null,
        'a.txt',
        'b.md',
        'c.txt',
        null,
        'Zakończ Notatnik',
      ],
    );
    menu[4]!.wybierz();
    expect(otwarte, ['b.md']);
  });
}
