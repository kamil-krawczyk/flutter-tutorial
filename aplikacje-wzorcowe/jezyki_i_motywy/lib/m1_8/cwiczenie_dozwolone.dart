/// Tylko klucze zaczynające się jednym z [przedrostki]: reszty tekstów
/// serwer nie może zmienić.
Map<String, List<String>> tylkoDozwolone(
  Map<String, List<String>> parametry,
  Set<String> przedrostki,
) => {
  for (final MapEntry(key: klucz, value: argumenty) in parametry.entries)
    if (przedrostki.any(klucz.startsWith)) klucz: argumenty,
};
