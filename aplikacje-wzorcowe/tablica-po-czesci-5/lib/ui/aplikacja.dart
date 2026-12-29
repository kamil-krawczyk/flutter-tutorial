import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/pseudo.dart';
import '../wspolne/rama.dart';
import 'nawigacja/trasy.dart';
import 'nawigacja/tytul_karty.dart';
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
    // Ekran na wierzchu: po każdej nawigacji MaterialApp buduje się od nowa,
    // a onGenerateTitle liczy nowy tytuł karty (web 4.1).
    final ekran = ref.watch(opisEkranuProvider);
    return MediaQuery(
      // Nad MaterialApp (moduł 2.6): z tych danych wybiera on motyw
      // wysokiego kontrastu, a ekrany biorą z nich skalę tekstu.
      data: zUstawieniami(MediaQuery.of(context), wyglad),
      child: MaterialApp.router(
        routerConfig: ref.watch(routerProvider),
        builder: rama,
        onGenerateTitle: (context) => tytulKarty(context.l10n, ekran),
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
