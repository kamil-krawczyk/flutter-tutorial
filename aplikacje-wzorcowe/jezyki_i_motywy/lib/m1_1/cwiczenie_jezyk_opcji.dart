import 'package:material_ui/material_ui.dart';

/// Zamienia wartość opcji JEZYK (pl, en_GB, en-GB, zh_Hant_TW) na Locale.
Locale? jezykZOpcji(String tekst) {
  if (tekst.isEmpty) return null;
  return switch (tekst.split(RegExp('[-_]'))) {
    [final jezyk] => Locale(jezyk),
    [final jezyk, final skrypt] when skrypt.length == 4 => Locale.fromSubtags(
      languageCode: jezyk,
      scriptCode: skrypt,
    ),
    [final jezyk, final region] => Locale(jezyk, region),
    [final jezyk, final skrypt, final region] => Locale.fromSubtags(
      languageCode: jezyk,
      scriptCode: skrypt,
      countryCode: region,
    ),
    _ => null,
  };
}

/// Wersja jezykUruchomienia(), która rozumie regiony i skrypty.
Locale? jezykUruchomieniaZRegionem() =>
    jezykZOpcji(const String.fromEnvironment('JEZYK'));
