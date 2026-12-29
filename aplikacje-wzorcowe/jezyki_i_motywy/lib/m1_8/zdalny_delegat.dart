import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'magazyn_tekstow.dart';
import 'zdalne_lokalizacje.dart';

/// Delegat w miejsce AppLocalizations.delegate: teksty wbudowane
/// nadpisane paczką z serwera.
class ZdalnyDelegat extends LocalizationsDelegate<AppLocalizations> {
  const ZdalnyDelegat(this.magazyn);

  final MagazynTekstow magazyn;

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.delegate.isSupported(locale);

  @override
  Future<AppLocalizations> load(Locale locale) {
    final baza = lookupAppLocalizations(locale);
    final zapisana = magazyn.zPamieci(baza.localeName);
    // Zawsze pytamy serwer: nowa wersja trafi do pamięci podręcznej.
    final pobieranie = magazyn.pobierz(baza.localeName);
    if (zapisana != null) {
      // Bez czekania na sieć: nowa wersja pokaże się przy następnym load.
      return SynchronousFuture(ZdalneLokalizacje(baza, zapisana));
    }
    // Pierwsze uruchomienie: czekamy na serwer najdłużej
    // magazyn.czasOczekiwania. pobierz() nigdy nie kończy się błędem.
    return pobieranie.then(
      (paczka) => paczka == null ? baza : ZdalneLokalizacje(baza, paczka),
    );
  }

  @override
  bool shouldReload(ZdalnyDelegat old) => old.magazyn != magazyn;
}
