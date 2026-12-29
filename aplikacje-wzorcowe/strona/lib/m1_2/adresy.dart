import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'router.dart';

void main() {
  // Adresy bez krzyżyka: /przepis/zupa-dyniowa zamiast /#/przepis/zupa-dyniowa.
  usePathUrlStrategy();
  runApp(ProviderScope(child: AplikacjaAdresow(router: utworzRouter())));
  // --dart-define=SEMANTYKA=true: tekst w DOM od startu, więc Cmd+F
  // przeglądarki go znajdzie (sekcja 4 wyjaśnia, co to kosztuje).
  if (const bool.fromEnvironment('SEMANTYKA')) {
    SemanticsBinding.instance.ensureSemantics();
  }
}

/// Ta sama konfiguracja co AplikacjaPrzykladu, ale z routerem.
/// onGenerateTitle daje tytuł zapasowy; dokładny tytuł ustawia każda strona.
class AplikacjaAdresow extends StatelessWidget {
  const AplikacjaAdresow({super.key, required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      routerConfig: router,
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezykUruchomienia(),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
    );
  }
}
