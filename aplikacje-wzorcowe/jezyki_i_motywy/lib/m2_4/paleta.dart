import 'package:material_ui/material_ui.dart';

import '../wspolne/motyw.dart';

/// Kolory akcentu do wyboru na ekranie. Klucze to wartości `select`
/// w komunikacie akcentKolor (nazwy kolorów dla czytników ekranu).
const paletaAkcentow = <String, Color>{
  'niebieski': kolorZrodlowy,
  'turkusowy': Color(0xFF00897B),
  'zielony': Color(0xFF43A047),
  'zolty': Color(0xFFFBC02D),
  'pomaranczowy': Color(0xFFF57C00),
  'czerwony': Color(0xFFD32F2F),
  'rozowy': Color(0xFFD81B60),
  'fioletowy': Color(0xFF7E57C2),
  'szary': Color(0xFF757575),
};

/// Kolor z zapisu #RRGGBB; null, gdy zapis jest niepoprawny.
Color? kolorZTekstu(String tekst) {
  final dopasowanie = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(tekst);
  if (dopasowanie == null) return null;
  return Color(0xFF000000 | int.parse(dopasowanie.group(1)!, radix: 16));
}
