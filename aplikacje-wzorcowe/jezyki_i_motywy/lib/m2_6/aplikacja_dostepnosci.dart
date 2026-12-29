import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../m1_4/jezyk.dart';
import '../m2_3/aplikacja_motywu.dart' show czasPrzejscia;
import '../m2_3/tryb_motywu.dart';
import '../m2_4/aplikacja_akcentu.dart';
import '../m2_4/wybrany_akcent.dart';
import '../m2_5/motyw_skorki.dart';
import '../m2_5/wybrana_skorka.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/pseudo.dart';
import '../wspolne/wybor_jezyka.dart';
import 'ustawienia_dostepnosci.dart';

part 'aplikacja_dostepnosci.g.dart';

/// Motyw z wyraźnym fokusem przycisków: obrys 2 piksele na zewnątrz
/// krawędzi w kolorze onSurface, widoczny na każdym tle ekranu.
ThemeData zWidocznymFokusem(ThemeData motyw) {
  final obrys = ButtonStyle(
    side: WidgetStateProperty.resolveWith(
      (stany) => stany.contains(WidgetState.focused)
          ? BorderSide(
              color: motyw.colorScheme.onSurface,
              width: 2,
              strokeAlign: BorderSide.strokeAlignOutside,
            )
          : null, // pozostałe stany: ramka z motywu albo domyślna
    ),
  );
  // merge: pola obrysu wygrywają, resztę (np. kształt ze skórki) zachowuje.
  return motyw.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: obrys.merge(motyw.filledButtonTheme.style),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: obrys.merge(motyw.outlinedButtonTheme.style),
    ),
    textButtonTheme: TextButtonThemeData(
      style: obrys.merge(motyw.textButtonTheme.style),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: obrys.merge(motyw.iconButtonTheme.style),
    ),
  );
}

/// Motywy zwykłe i motywy wysokiego kontrastu.
typedef MotywyDostepnosci = ({Motywy zwykle, Motywy kontrastowe});

/// Motywy ze skórki (moduł 2.5) z widocznym fokusem. Wysoki kontrast to
/// ta sama skórka i ten sam kolor z poziomem kontrastu 1.
@riverpod
MotywyDostepnosci motywyDostepnosci(Ref ref) {
  final skorka = ref.watch(aktywnaSkorkaProvider);
  final akcent = ref.watch(wybranyAkcentProvider);
  final paleta =
      skorka.paleta ??
      (
        kolor: ref.watch(zrodloAkcentuProvider),
        wariant: akcent.wariant,
        kontrast: akcent.kontrast,
      );
  final kontrastowa = (
    kolor: paleta.kolor,
    wariant: paleta.wariant,
    kontrast: 1.0,
  );
  ThemeData dla(Brightness jasnosc, {required bool wysoki}) =>
      zWidocznymFokusem(
        motywSkorki(skorka, wysoki ? kontrastowa : paleta, jasnosc),
      );
  return (
    zwykle: (
      jasny: dla(Brightness.light, wysoki: false),
      ciemny: dla(Brightness.dark, wysoki: false),
    ),
    kontrastowe: (
      jasny: dla(Brightness.light, wysoki: true),
      ciemny: dla(Brightness.dark, wysoki: true),
    ),
  );
}

/// Rama przykładów z ustawieniami dostępności nad MaterialApp.
class AplikacjaDostepnosci extends ConsumerWidget {
  const AplikacjaDostepnosci({super.key, required this.ekran});

  final Widget ekran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motywy = ref.watch(motywyDostepnosciProvider);
    return MediaQuery(
      // Nad MaterialApp: z tych danych wybiera on motyw, a ekrany
      // biorą z nich skalę tekstu i pogrubienie.
      data: zUstawieniami(
        MediaQuery.of(context),
        ref.watch(ustawieniaDostepnosciProvider),
      ),
      child: MaterialApp(
        onGenerateTitle: (context) => context.l10n.tytulAplikacji,
        theme: motywy.zwykle.jasny,
        darkTheme: motywy.zwykle.ciemny,
        highContrastTheme: motywy.kontrastowe.jasny,
        highContrastDarkTheme: motywy.kontrastowe.ciemny,
        themeMode: ref.watch(wybranyMotywProvider),
        themeAnimationDuration: czasPrzejscia,
        themeAnimationCurve: Curves.easeInOut,
        localizationsDelegates: delegatyTekstow,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: ref.watch(jezykAplikacjiProvider),
        localeListResolutionCallback: wybierzJezyk,
        debugShowCheckedModeBanner: false,
        home: ekran,
      ),
    );
  }
}
