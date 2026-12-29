import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/motyw.dart';
import '../wspolne/rama.dart';
import 'nawigacja/trasy.dart';
import 'ustawienia/ustawienia.dart';

/// Korzeń aplikacji: motywy, języki i router.
class AplikacjaTablicy extends ConsumerWidget {
  const AplikacjaTablicy({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Do czasu odczytu preferencji (i po błędzie odczytu): wartości
    // z --dart-define. null w AsyncData to wybrany „język systemu”.
    final jezyk = switch (ref.watch(jezykAplikacjiProvider)) {
      AsyncValue(:final value, hasValue: true) => value,
      _ => jezykUruchomienia(),
    };
    final tryb =
        ref.watch(trybMotywuProvider).value ?? trybMotywuUruchomienia();
    return MaterialApp.router(
      routerConfig: ref.watch(routerProvider),
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: tryb,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezyk,
      debugShowCheckedModeBanner: false,
    );
  }
}
