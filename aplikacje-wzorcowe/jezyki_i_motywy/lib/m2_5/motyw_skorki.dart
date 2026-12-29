import 'package:material_ui/material_ui.dart';

import '../wspolne/tokeny.dart';
import 'skorka.dart';

/// Motyw ze skórki: paleta, tokeny i motywy komponentów z jej wartości.
ThemeData motywSkorki(Skorka skorka, Paleta paleta, Brightness jasnosc) {
  final wymiary = skorka.wymiary;
  final baza = ThemeData(
    colorScheme: schematSkorki(skorka, paleta, jasnosc),
    visualDensity: skorka.gestosc,
    textTheme: _tytuly(skorka.gruboscTytulow),
    cardTheme: CardThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(wymiary.promienDuzy),
      ),
    ),
    extensions: [
      KoloryStatusow.zharmonizowane(
        zrodlo: paleta.kolor,
        jasnosc: jasnosc,
        kontrast: paleta.kontrast,
      ),
      wymiary,
    ],
  );
  if (!skorka.zaokraglonePrzyciski) return baza;
  final ksztalt = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(wymiary.promienMaly),
  );
  return baza.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: ksztalt),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: ksztalt),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: ksztalt),
    ),
  );
}

/// Grubość stylów tytułowych. ThemeData łączy ten TextTheme z domyślnym,
/// więc kolory i krój zostają, a rozmiary dołoży Theme.of.
TextTheme? _tytuly(FontWeight? grubosc) {
  if (grubosc == null) return null;
  final styl = TextStyle(fontWeight: grubosc);
  return TextTheme(
    displayLarge: styl,
    displayMedium: styl,
    displaySmall: styl,
    headlineLarge: styl,
    headlineMedium: styl,
    headlineSmall: styl,
    titleLarge: styl,
    titleMedium: styl,
    titleSmall: styl,
  );
}
