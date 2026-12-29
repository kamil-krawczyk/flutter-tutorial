import 'package:material_ui/material_ui.dart';

/// Wybiera język aplikacji z listy języków użytkownika.
///
/// Zwraca pierwszy język z listy, który aplikacja zna, razem z regionem
/// i skryptem (np. en_GB, a nie samo en). Gdy żaden nie pasuje, zwraca null
/// i Flutter użyje swojego algorytmu, czyli pierwszego z supportedLocales.
Locale? wybierzJezyk(List<Locale>? preferowane, Iterable<Locale> obslugiwane) {
  final znane = {for (final jezyk in obslugiwane) jezyk.languageCode};
  for (final jezyk in preferowane ?? const <Locale>[]) {
    if (znane.contains(jezyk.languageCode)) return jezyk;
  }
  return null;
}
