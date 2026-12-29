import 'package:material_ui/material_ui.dart';

import 'tokeny.dart';

/// Kolor źródłowy: Material 3 wylicza z niego całą paletę barw.
const kolorZrodlowy = Color(0xFF3F6FB5);

/// Motyw jasny i ciemny z koloru źródłowego, z tokenami. Bez parametrów
/// nazwanych: kolor źródłowy projektu, wariant tonalSpot, kontrast 0.
ThemeData motyw(
  Brightness jasnosc, {
  Color zrodlo = kolorZrodlowy,
  DynamicSchemeVariant wariant = DynamicSchemeVariant.tonalSpot,
  double kontrast = 0,
}) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: zrodlo,
    brightness: jasnosc,
    dynamicSchemeVariant: wariant,
    contrastLevel: kontrast,
  ),
  // Motyw komponentu też bierze wartość z tokenu.
  cardTheme: CardThemeData(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Wymiary.standardowe.promienDuzy),
    ),
  ),
  extensions: [
    KoloryStatusow.zharmonizowane(
      zrodlo: zrodlo,
      jasnosc: jasnosc,
      kontrast: kontrast,
    ),
    Wymiary.standardowe,
  ],
);
