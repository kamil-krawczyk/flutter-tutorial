import 'package:material_ui/material_ui.dart';

/// Kolor źródłowy: Material 3 wylicza z niego całą paletę barw.
const kolorZrodlowy = Color(0xFF3F6FB5);

/// Motyw jasny i ciemny z tego samego koloru źródłowego.
ThemeData motyw(Brightness jasnosc) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: kolorZrodlowy,
    brightness: jasnosc,
  ),
);
