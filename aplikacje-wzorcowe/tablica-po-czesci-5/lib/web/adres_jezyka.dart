import '../l10n/app_localizations.dart';

/// Kody języków aplikacji: pl, en, ar.
final kodyJezykow = {
  for (final jezyk in AppLocalizations.supportedLocales) jezyk.languageCode,
};

/// Pierwszy segment, który wygląda na znacznik języka: pl, de, en-GB.
/// Żadna trasa pierwszego poziomu nie ma nazwy z dwóch albo trzech liter.
final _znacznikJezyka = RegExp(r'^[a-zA-Z]{2,3}([-_][a-zA-Z0-9]{2,8})*$');

/// Adres przeglądarki rozłożony na język (null: brak albo nieznany)
/// i adres w aplikacji, który dostaje router.
typedef AdresZJezykiem = ({String? jezyk, String adres});

/// `/pl/projekty/1?zadanie=3` → (pl, `/projekty/1?zadanie=3`),
/// `/en-GB/projekty` → (en, `/projekty`), `/de/projekty` → (null, `/projekty`),
/// `/projekty` → (null, `/projekty`).
AdresZJezykiem rozbierzAdres(String sciezka) {
  final koniec = sciezka.indexOf(RegExp('[/?#]'), 1);
  final pierwszy = sciezka.substring(1, koniec == -1 ? null : koniec);
  if (!_znacznikJezyka.hasMatch(pierwszy)) return (jezyk: null, adres: sciezka);
  final reszta = koniec == -1 ? '' : sciezka.substring(koniec);
  final kod = pierwszy.split(RegExp('[-_]')).first.toLowerCase();
  return (
    jezyk: kodyJezykow.contains(kod) ? kod : null,
    adres: reszta.startsWith('/') ? reszta : '/$reszta',
  );
}

/// Odwrotność [rozbierzAdres]: (pl, `/projekty/1`) → `/pl/projekty/1`.
String zlozAdres(String? jezyk, String adres) => switch (jezyk) {
  null => adres,
  _ when adres == '/' => '/$jezyk',
  _ => '/$jezyk$adres',
};
