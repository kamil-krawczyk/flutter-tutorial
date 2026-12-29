import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../m1_4/jezyk.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/pseudo.dart';
import '../wspolne/wybor_jezyka.dart';
import 'tryb_motywu.dart';

/// Czas przejścia między motywami (domyślnie w MaterialApp 200 ms).
const czasPrzejscia = Duration(milliseconds: 400);

/// Rama przykładów z językiem i trybem motywu z providerów.
class AplikacjaMotywu extends ConsumerWidget {
  const AplikacjaMotywu({super.key, required this.ekran});

  final Widget ekran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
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
