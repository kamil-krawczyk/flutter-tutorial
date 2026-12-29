import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

/// Współczynnik kontrastu WCAG dwóch kolorów (1–21).
double kontrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

/// Minimalny kontrast zwykłego tekstu według WCAG 2 (poziom AA).
const progKontrastu = 4.5;

/// Para ról „treść na tle”. Nazwa to nazwy ról z API.
typedef ParaRol = ({String nazwa, Color tresc, Color tlo});

/// Pary palety, w których rola pierwsza jest tekstem na drugiej.
List<ParaRol> paryTekstu(ColorScheme s) => [
  (nazwa: 'onPrimary / primary', tresc: s.onPrimary, tlo: s.primary),
  (
    nazwa: 'onPrimaryContainer / primaryContainer',
    tresc: s.onPrimaryContainer,
    tlo: s.primaryContainer,
  ),
  (
    nazwa: 'onSecondaryContainer / secondaryContainer',
    tresc: s.onSecondaryContainer,
    tlo: s.secondaryContainer,
  ),
  (nazwa: 'primary / surface', tresc: s.primary, tlo: s.surface),
  (nazwa: 'onSurface / surface', tresc: s.onSurface, tlo: s.surface),
];

/// Pary poniżej progu WCAG AA z ich kontrastem, od najsłabszej.
List<(ParaRol, double)> slabeKontrasty(ColorScheme s) {
  final slabe = [
    for (final para in paryTekstu(s))
      if (kontrast(para.tresc, para.tlo) case final k when k < progKontrastu)
        (para, k),
  ];
  return slabe..sort((a, b) => a.$2.compareTo(b.$2));
}

/// Kolor prawie bez barwy (szarość, biel, czerń): jego odcień nic
/// nie znaczy, a tonalSpot i vibrant wezmą z niego tylko odcień.
bool bezBarwy(Color kolor) => Hct.fromInt(kolor.toARGB32()).chroma < 8;
