import 'package:material_ui/material_ui.dart';

/// Język do zaproponowania użytkownikowi, który wybrał [wybor] ręcznie,
/// a system mówi dziś innym językiem aplikacji. Null: nie ma czego proponować.
Locale? propozycjaJezyka(
  String? wybor,
  List<Locale> systemowe,
  Iterable<Locale> obslugiwane,
) {
  if (wybor == null) return null; // „jak w systemie”: system już decyduje
  final znane = {for (final jezyk in obslugiwane) jezyk.languageCode};
  for (final jezyk in systemowe) {
    if (!znane.contains(jezyk.languageCode)) continue;
    // Pierwszy znany język systemu: proponuj, jeśli inny niż wybrany.
    return jezyk.languageCode == wybor ? null : jezyk;
  }
  return null;
}
