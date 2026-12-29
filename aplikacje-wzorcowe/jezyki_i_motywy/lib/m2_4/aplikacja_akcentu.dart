import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../m1_4/jezyk.dart';
import '../m2_3/aplikacja_motywu.dart' show czasPrzejscia;
import '../m2_3/tryb_motywu.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/pseudo.dart';
import '../wspolne/wybor_jezyka.dart';
import 'wybrany_akcent.dart';

part 'aplikacja_akcentu.g.dart';

/// Para motywów dla MaterialApp.
typedef Motywy = ({ThemeData jasny, ThemeData ciemny});

/// Motywy z wybranego akcentu. Liczone raz na zmianę ustawień,
/// a nie przy każdej przebudowie ramy.
@riverpod
Motywy motywyAkcentu(Ref ref) {
  final zrodlo = ref.watch(zrodloAkcentuProvider);
  final akcent = ref.watch(wybranyAkcentProvider);
  ThemeData dla(Brightness jasnosc) => motyw(
    jasnosc,
    zrodlo: zrodlo,
    wariant: akcent.wariant,
    kontrast: akcent.kontrast,
  );
  return (jasny: dla(Brightness.light), ciemny: dla(Brightness.dark));
}

/// Rama przykładów: język, tryb i motywy z providerów.
class AplikacjaAkcentu extends ConsumerWidget {
  const AplikacjaAkcentu({super.key, required this.ekran, this.motywy});

  final Widget ekran;

  /// Skąd wziąć motywy; domyślnie z akcentu (moduł 2.5 podaje skórkę).
  final ProviderListenable<Motywy>? motywy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wybrane = ref.watch(motywy ?? motywyAkcentuProvider);
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: wybrane.jasny,
      darkTheme: wybrane.ciemny,
      themeMode: ref.watch(wybranyMotywProvider),
      themeAnimationDuration: czasPrzejscia,
      themeAnimationCurve: Curves.easeInOut,
      localizationsDelegates: delegatyTekstow,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: ref.watch(jezykAplikacjiProvider),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
      home: ekran,
    );
  }
}
