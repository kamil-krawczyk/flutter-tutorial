import 'package:material_ui/material_ui.dart';

import 'kontrast.dart';
import 'wybrany_akcent.dart';

/// Najniższy poziom z [poziomyKontrastu], przy którym paleta z koloru
/// [zrodlo] w wariancie [wariant] nie ma słabych par w żadnym motywie.
/// Null, gdy nie wystarcza żaden.
double? najnizszyCzytelnyKontrast(Color zrodlo, DynamicSchemeVariant wariant) {
  for (final poziom in poziomyKontrastu) {
    final czytelny = Brightness.values.every(
      (jasnosc) => slabeKontrasty(
        ColorScheme.fromSeed(
          seedColor: zrodlo,
          brightness: jasnosc,
          dynamicSchemeVariant: wariant,
          contrastLevel: poziom,
        ),
      ).isEmpty,
    );
    if (czytelny) return poziom;
  }
  return null;
}
