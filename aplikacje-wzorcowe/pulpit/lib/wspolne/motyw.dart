import 'package:material_ui/material_ui.dart';

/// Kolor źródłowy: Material 3 wylicza z niego całą paletę barw.
const kolorZrodlowy = Color(0xFF3F6FB5);

/// Motyw jasny i ciemny z tego samego koloru źródłowego. Inne [zrodlo]
/// to np. kolor akcentu systemu (moduł 3.1).
ThemeData motyw(Brightness jasnosc, {Color zrodlo = kolorZrodlowy}) =>
    ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: zrodlo, brightness: jasnosc),
    );
