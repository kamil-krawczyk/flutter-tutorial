import 'package:material_ui/material_ui.dart';

import 'motyw.dart';

/// Kolory akcentu do wyboru. Klucze to wartości `select` w ARB
/// (ustawieniaKolor) i wartości zapisane w preferencjach.
const akcenty = <String, Color>{
  'niebieski': kolorZrodlowy,
  'turkusowy': Color(0xFF00897B),
  'zielony': Color(0xFF43A047),
  'pomaranczowy': Color(0xFFF57C00),
  'czerwony': Color(0xFFD32F2F),
  'fioletowy': Color(0xFF7E57C2),
};

/// Skórka: paleta marki albo akcent użytkownika i kształt elementów.
class Skorka {
  const Skorka({required this.id, this.marka, this.promien});

  /// Identyfikator: wartość `select` w ARB (ustawieniaNazwaSkorki).
  final String id;

  /// Stały kolor źródłowy marki; null: kolor akcentu użytkownika.
  final Color? marka;

  /// Promień zaokrągleń kart, przycisków i dialogów; null: kształty
  /// domyślne Material 3.
  final double? promien;
}

/// Skórki aplikacji, w kolejności na ekranie ustawień. Pierwsza jest
/// domyślna.
const skorki = [
  Skorka(id: 'domyslna'),
  Skorka(id: 'ostra', promien: 2),
  Skorka(id: 'marka', marka: Color(0xFF2E7D32), promien: 8),
];

/// Skórka o identyfikatorze [id]; nieznany (np. z innej wersji
/// aplikacji) daje domyślną.
Skorka skorka(String id) =>
    skorki.firstWhere((s) => s.id == id, orElse: () => skorki.first);
