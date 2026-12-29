import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/pseudo.dart';
import '../wspolne/rama.dart';
import 'nawigacja/trasy.dart';
import 'ustawienia/ustawienia.dart';
import 'ustawienia/wyglad.dart';

/// Korzeń aplikacji: motywy, języki i router.
class AplikacjaTablicy extends ConsumerWidget {
  const AplikacjaTablicy({
    super.key,
    this.delegaty = delegatyTekstow,
    this.rama,
  });

  /// Tłumaczenia; testy podstawiają tu pseudolokalizację.
  final List<LocalizationsDelegate<Object?>> delegaty;

  /// Rama wokół ekranów (MaterialApp.builder); desktop dokłada w niej
  /// menu, skróty i zasobnik (lib/pulpit/rama.dart).
  final TransitionBuilder? rama;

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
    final wyglad = ref.watch(ustawieniaWygladuProvider).value ?? const Wyglad();
    final motywy = ref.watch(motywyProvider);
    return MediaQuery(
      // Nad MaterialApp (moduł 2.6): z tych danych wybiera on motyw
      // wysokiego kontrastu, a ekrany biorą z nich skalę tekstu.
      data: zUstawieniami(MediaQuery.of(context), wyglad),
      child: MaterialApp.router(
        routerConfig: ref.watch(routerProvider),
        builder: rama,
        onGenerateTitle: (context) => context.l10n.tytulAplikacji,
        theme: motywy.jasny,
        darkTheme: motywy.ciemny,
        highContrastTheme: motywy.kontrastowyJasny,
        highContrastDarkTheme: motywy.kontrastowyCiemny,
        themeMode: tryb,
        localizationsDelegates: delegaty,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: jezyk,
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
