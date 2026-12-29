import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../m1_2/dziennik.dart';
import '../m1_4/jezyk.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'adres.dart';
import 'ekrany.dart';

part 'web.g.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaWeb()));
}

/// Router stron z językiem w pierwszym segmencie adresu: /pl/dziennik.
@Riverpod(keepAlive: true)
GoRouter routerJezyka(Ref ref) {
  final router = GoRouter(
    redirect: (context, state) => przekierowanieJezyka(
      state.uri,
      jezykDomyslny(ref.read(jezykiSystemuProvider)),
    ),
    errorBuilder: (context, state) => const EkranBledu(),
    routes: [
      ShellRoute(
        builder: (context, state, child) => RamaJezykow(child: child),
        routes: [
          GoRoute(
            path: '/:jezyk',
            name: 'start',
            builder: (context, state) => const EkranWeb(),
            routes: [
              GoRoute(
                path: 'dziennik',
                name: 'dziennik',
                builder: (context, state) => const EkranDziennika(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}

/// Tytuł karty przeglądarki dla bieżącej trasy.
String tytulKarty(AppLocalizations l10n, RouteMatchList stan) {
  if (stan.isError) return l10n.webTytulKarty(l10n.webBrakStrony);
  return switch (stan.lastOrNull?.route.name) {
    'start' => l10n.webTytulKarty(l10n.webTytul),
    'dziennik' => l10n.webTytulKarty(l10n.arbTytul),
    _ => l10n.tytulAplikacji,
  };
}

/// Aplikacja, której język wynika z adresu strony.
class AplikacjaWeb extends ConsumerStatefulWidget {
  const AplikacjaWeb({super.key});

  @override
  ConsumerState<AplikacjaWeb> createState() => _AplikacjaWebState();
}

class _AplikacjaWebState extends ConsumerState<AplikacjaWeb> {
  late final GoRouter _router = ref.read(routerJezykaProvider);

  /// Trasa po ostatniej nawigacji i adres, z którego bierzemy język.
  /// Przed pierwszą nawigacją: adres startowy strony.
  late RouteMatchList _stan = _router.routerDelegate.currentConfiguration;
  late Uri _adres = _router.routeInformationProvider.value.uri;

  @override
  void initState() {
    super.initState();
    _router.routerDelegate.addListener(_poNawigacji);
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_poNawigacji);
    super.dispose();
  }

  void _poNawigacji() {
    void odswiez() {
      if (!mounted) return;
      setState(() {
        _stan = _router.routerDelegate.currentConfiguration;
        _adres = _stan.uri;
      });
    }

    // Trasę startową Router ustala w trakcie budowania drzewa, a wtedy
    // setState rodzica jest zabronione: odśwież dopiero po klatce.
    final faza = SchedulerBinding.instance.schedulerPhase;
    if (faza == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => odswiez());
    } else {
      odswiez();
    }
  }

  @override
  Widget build(BuildContext context) {
    final przegladarka = ref.watch(jezykiSystemuProvider);
    return MaterialApp.router(
      routerConfig: _router,
      onGenerateTitle: (context) => tytulKarty(context.l10n, _stan),
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezykZRegionem(jezykZAdresu(_adres), przegladarka),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
    );
  }
}
