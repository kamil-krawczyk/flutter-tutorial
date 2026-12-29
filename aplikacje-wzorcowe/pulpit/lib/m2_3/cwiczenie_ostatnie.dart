import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'ikona_zasobnika.dart';
import 'zasobnik.dart';

/// Menu ikony z najwyżej [ile] ostatnio otwieranymi plikami między
/// „Nowa notatka” a „Zakończ”, oddzielonymi kreskami.
List<PozycjaMenu?> menuZOstatnimi(
  AppLocalizations l10n, {
  required VoidCallback pokaz,
  required VoidCallback nowa,
  required VoidCallback zakoncz,
  required List<({String nazwa, VoidCallback otworz})> ostatnie,
  int ile = 3,
}) {
  final menu = menuZasobnika(l10n, pokaz: pokaz, nowa: nowa, zakoncz: zakoncz);
  if (ostatnie.isEmpty) return menu;
  return [
    ...menu.take(2),
    null,
    for (final plik in ostatnie.take(ile))
      (etykieta: plik.nazwa, wybierz: plik.otworz),
    ...menu.skip(2),
  ];
}
