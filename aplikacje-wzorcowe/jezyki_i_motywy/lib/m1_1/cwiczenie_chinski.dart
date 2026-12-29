import 'package:material_ui/material_ui.dart';

/// Regiony, w których pisze się po chińsku pismem tradycyjnym.
const _regionyTradycyjne = {'TW', 'HK', 'MO'};

/// Uzupełnia brakujący skrypt chińskiego (Linux go nie podaje),
/// a potem wybiera język domyślnym algorytmem Fluttera.
Locale? wybierzZChinskim(
  List<Locale>? preferowane,
  Iterable<Locale> obslugiwane,
) {
  final uzupelnione = [
    for (final jezyk in preferowane ?? const <Locale>[])
      if (jezyk.languageCode == 'zh' &&
          jezyk.scriptCode == null &&
          _regionyTradycyjne.contains(jezyk.countryCode))
        Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hant',
          countryCode: jezyk.countryCode,
        )
      else
        jezyk,
  ];
  return basicLocaleListResolution(uzupelnione, obslugiwane);
}
