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

/// Skrót: context.l10n zamiast AppLocalizations.of(context).
extension Tlumaczenia on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
