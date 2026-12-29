import 'package:material_ui/material_ui.dart';

/// Styl przycisku akcji niszczącej (np. „Usuń projekt”): tło error,
/// treść onError. Stan wyłączony zostaje domyślny.
ButtonStyle stylNiszczacy(ColorScheme schemat) => FilledButton.styleFrom(
  backgroundColor: schemat.error,
  foregroundColor: schemat.onError,
);
