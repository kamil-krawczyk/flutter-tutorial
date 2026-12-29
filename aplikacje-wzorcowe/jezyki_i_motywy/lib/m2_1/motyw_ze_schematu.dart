import 'package:material_ui/material_ui.dart';

/// Pełny motyw z palety: ThemeData(colorScheme:) wylicza z niej style
/// tekstu i tła, a motywy komponentów biorą z niej kolory.
ThemeData motywZeSchematu(ColorScheme schemat) {
  final baza = ThemeData(colorScheme: schemat);
  return baza.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        // Ramka w kolorze primary tylko pod kursorem. Dla innych stanów
        // null: przycisk weźmie ramkę domyślną.
        side: WidgetStateProperty.resolveWith(
          (stany) => stany.contains(WidgetState.hovered)
              ? BorderSide(color: schemat.primary, width: 2)
              : null,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: schemat.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: schemat.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
    ),
  );
}
