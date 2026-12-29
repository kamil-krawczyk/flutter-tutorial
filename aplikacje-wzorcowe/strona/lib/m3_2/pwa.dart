import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../l10n/app_localizations.dart';
import '../m1_2/router.dart';
import '../m2_1/cwiczenie_siec.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'pasek_sieci.dart';

void main() {
  usePathUrlStrategy();
  final siec = stanSieci();
  final router = utworzRouter();
  runApp(
    ProviderScope(
      child: MaterialApp.router(
        routerConfig: router,
        builder: (context, child) => PasekSieci(siec: siec, child: child!),
        onGenerateTitle: (context) => context.l10n.tytulAplikacji,
        theme: motyw(Brightness.light),
        darkTheme: motyw(Brightness.dark),
        themeMode: trybMotywuUruchomienia(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: jezykUruchomienia(),
        localeListResolutionCallback: wybierzJezyk,
        debugShowCheckedModeBanner: false,
      ),
    ),
  );
  zarejestrujSerwisWorker();
}

/// Rejestruje web/sw.js. Tylko w buildzie release: w trybie debug pliki
/// zmieniają się co chwilę. Bez bezpiecznego kontekstu (http poza
/// localhost) navigator.serviceWorker nie istnieje.
Future<void> zarejestrujSerwisWorker() async {
  if (!kReleaseMode || !web.window.isSecureContext) return;
  final serwisy = web.window.navigator.serviceWorker;
  try {
    await serwisy.register('sw.js'.toJS).toDart;
    final rejestracja = await serwisy.ready.toDart;
    // Pliki pobrane, zanim service worker zaczął działać: dokument i zasoby
    // z własnego źródła. Service worker zapisze je w pamięci.
    final zrodlo = web.window.location.origin;
    final adresy = [
      web.document.baseURI,
      for (final wpis
          in web.window.performance.getEntriesByType('resource').toDart)
        if (wpis.name.startsWith(zrodlo)) wpis.name,
    ];
    rejestracja.active?.postMessage([for (final a in adresy) a.toJS].toJS);
  } catch (blad) {
    web.console.warn('Nie udało się zarejestrować sw.js: $blad'.toJS);
  }
}
