import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'pseudo_lokalizacje.dart';

/// Czy uruchomić z pseudolokalizacją (--dart-define=PSEUDO=true).
const pseudolokalizacja = bool.fromEnvironment('PSEUDO');

const _akcenty = {
  'a': 'á', 'c': 'ç', 'e': 'é', 'i': 'í', 'n': 'ñ', 'o': 'ó', 'u': 'ú', //
  'y': 'ý', 'A': 'Á', 'C': 'Ç', 'E': 'É', 'I': 'Í', 'N': 'Ñ', 'O': 'Ó', //
  'U': 'Ú', 'Y': 'Ý',
};

/// Tekst po pseudolokalizacji: litery z akcentami, nawiasy na brzegach
/// i dopełnienie o 40% długości, np. „Zapisz” → „[Zápísz ~~~]”.
String pseudo(String tekst) {
  final litery = tekst.split('').map((z) => _akcenty[z] ?? z).join();
  final dopelnienie = '~' * (tekst.length * 0.4).ceil();
  return '[$litery $dopelnienie]';
}

/// Delegat w miejsce AppLocalizations.delegate: te same języki,
/// teksty po pseudolokalizacji.
class PseudoDelegat extends LocalizationsDelegate<AppLocalizations> {
  const PseudoDelegat();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.delegate.isSupported(locale);

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(PseudoLokalizacje(lookupAppLocalizations(locale)));

  @override
  bool shouldReload(PseudoDelegat old) => false;
}

/// Delegaty ramy przykładów: zwykłe albo z pseudolokalizacją.
const List<LocalizationsDelegate<Object?>> delegatyTekstow = [
  if (pseudolokalizacja) PseudoDelegat() else AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];
