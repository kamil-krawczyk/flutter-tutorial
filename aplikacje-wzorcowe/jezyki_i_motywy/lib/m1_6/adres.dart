import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/wybor_jezyka.dart';

/// Kody języków aplikacji: en, ar, pl.
final kodyJezykow = {
  for (final jezyk in AppLocalizations.supportedLocales) jezyk.languageCode,
};

/// Pierwszy segment, który wygląda na znacznik języka: de, en-GB, zh_Hant.
final _znacznikJezyka = RegExp(r'^[a-zA-Z]{2,3}([-_][a-zA-Z0-9]{2,8})*$');

/// Kod języka z pierwszego segmentu adresu albo null, gdy go tam nie ma.
String? jezykZAdresu(Uri adres) {
  final segmenty = adres.pathSegments;
  if (segmenty.isEmpty || !kodyJezykow.contains(segmenty.first)) return null;
  return segmenty.first;
}

/// Język dla adresu bez języka: pierwszy znany z listy przeglądarki.
String jezykDomyslny(List<Locale> przegladarka) {
  const obslugiwane = AppLocalizations.supportedLocales;
  final jezyk =
      wybierzJezyk(przegladarka, obslugiwane) ??
      basicLocaleListResolution(przegladarka, obslugiwane);
  return jezyk.languageCode;
}

/// Adres w postaci `/<język>/…` albo null, gdy adres już ją ma.
/// /dziennik → /pl/dziennik, /en-GB/dziennik → /en/dziennik,
/// /de/dziennik → /pl/dziennik (dla domyślnego pl).
String? przekierowanieJezyka(Uri adres, String domyslny) {
  if (jezykZAdresu(adres) != null) return null;
  final segmenty = adres.pathSegments;
  if (segmenty.isEmpty) return '/$domyslny';
  final pierwszy = segmenty.first;
  if (!_znacznikJezyka.hasMatch(pierwszy)) {
    // Stary adres bez języka: dopisz język na początku.
    return adres.replace(path: '/$domyslny${adres.path}').toString();
  }
  // Znacznik języka: sam kod języka, jeśli go znamy, inaczej domyślny.
  final kod = pierwszy.split(RegExp('[-_]')).first.toLowerCase();
  return adresWJezyku(adres, kodyJezykow.contains(kod) ? kod : domyslny);
}

/// Ten sam adres w innym języku: /pl/dziennik?x=1 → /en/dziennik?x=1.
String adresWJezyku(Uri adres, String kod) {
  final reszta = adres.path.replaceFirst(RegExp('^/[^/]*'), '');
  return adres.replace(path: '/$kod$reszta').toString();
}

/// Język z adresu z regionem z listy przeglądarki (en → en_GB),
/// tak jak jezykAplikacji z modułu 1.4.
Locale? jezykZRegionem(String? kod, List<Locale> przegladarka) {
  if (kod == null) return null;
  for (final jezyk in przegladarka) {
    if (jezyk.languageCode == kod) return jezyk;
  }
  return Locale(kod);
}
