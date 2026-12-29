import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'motyw.dart';
import 'wybor_jezyka.dart';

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

/// Wspólna rama przykładów: motyw jasny i ciemny oraz języki.
class AplikacjaPrzykladu extends StatelessWidget {
  const AplikacjaPrzykladu({super.key, required this.ekran});

  /// Ekran, który pokazuje dany przykład.
  final Widget ekran;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezykUruchomienia(),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
      home: ekran,
    );
  }
}

/// Skrót: context.l10n zamiast AppLocalizations.of(context).
extension Tlumaczenia on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
