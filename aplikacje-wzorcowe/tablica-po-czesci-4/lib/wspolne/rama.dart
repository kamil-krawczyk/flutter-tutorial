import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// Język wymuszony przy uruchomieniu (--dart-define=JEZYK=en) albo null,
/// gdy decyduje system lub przeglądarka.
Locale? jezykUruchomienia() {
  const jezyk = String.fromEnvironment('JEZYK');
  return jezyk.isEmpty ? null : Locale(jezyk);
}

/// Motyw wymuszony przy uruchomieniu (--dart-define=MOTYW=jasny|ciemny).
ThemeMode trybMotywuUruchomienia() =>
    switch (const String.fromEnvironment('MOTYW')) {
      'jasny' => ThemeMode.light,
      'ciemny' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

/// Otacza dane wstawiane do tłumaczeń (adresy e-mail, adresy stron)
/// znakami izolacji kierunku FSI i PDI (moduł 1.5): w zdaniu arabskim
/// adres zostaje w całości od lewej do prawej, a jego kropki i nawiasy
/// nie mieszają się ze zdaniem wokół.
String izoluj(String tekst) => '\u2068$tekst\u2069';

/// Skrót: context.l10n zamiast AppLocalizations.of(context).
extension Tlumaczenia on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
