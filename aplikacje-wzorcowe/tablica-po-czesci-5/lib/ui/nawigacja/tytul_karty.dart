import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../l10n/app_localizations.dart';
import '../projekty/projekty.dart';
import '../zadania/zadania_projektu.dart';
import 'adres_ekranu.dart';

part 'tytul_karty.g.dart';

/// Tyle o ekranie na wierzchu, ile potrzeba do tytułu karty: ścieżka
/// i nazwy z danych (null, dopóki dane się wczytują albo ich nie ma).
typedef OpisEkranu = ({String sciezka, String? projekt, String? zadanie});

/// Opis ekranu na wierzchu. Zmienia się po nawigacji i po zmianie nazwy
/// projektu albo tytułu zadania; rekord porównuje pola, więc inne zmiany
/// danych nie przebudowują aplikacji.
@riverpod
OpisEkranu opisEkranu(Ref ref) {
  final adres = ref.watch(adresEkranuProvider);
  final projekt = projektZAdresu(adres);
  final zadanie = zadanieZAdresu(adres);
  return (
    sciezka: adres.path,
    projekt: projekt == null
        ? null
        : ref.watch(projektProvider(projekt)).value?.name,
    zadanie: projekt == null || zadanie == null
        ? null
        : ref.watch(zadanieProvider(projekt, zadanie)).value?.title,
  );
}

/// Tytuł karty przeglądarki: „ekran – aplikacja”. Liczony w jednym
/// miejscu, w onGenerateTitle (i18n 1.6), z bieżącego ekranu.
String tytulKarty(AppLocalizations l10n, OpisEkranu ekran) {
  final projekt = ekran.projekt;
  final nazwa = switch (ekran.sciezka.split('/').skip(1).toList()) {
    // Przed pierwszą trasą (pusta ścieżka) i przy wczytywaniu sesji.
    [] || ['start'] => null,
    ['projekty'] => l10n.projektyTytul,
    ['projekty', _] when ekran.zadanie != null && projekt != null =>
      l10n.webWProjekcie(ekran.zadanie!, projekt),
    ['projekty', _] => projekt,
    ['projekty', _, 'czlonkowie'] when projekt != null => l10n.webWProjekcie(
      l10n.czlonkowieTytul,
      projekt,
    ),
    ['projekty', _, 'czlonkowie'] => l10n.czlonkowieTytul,
    ['logowanie'] => l10n.logowanieTytul,
    ['logowanie', 'serwer'] => l10n.serwerTytul,
    ['ustawienia'] => l10n.ustawieniaTytul,
    ['aktualizacja'] => l10n.aktualizacjaTytul,
    _ => l10n.nawigacjaNieZnalezionoTytul,
  };
  return nazwa == null
      ? l10n.tytulAplikacji
      : l10n.webTytulKarty(nazwa, l10n.tytulAplikacji);
}
