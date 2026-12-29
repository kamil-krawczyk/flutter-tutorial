import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'trasy.dart';

part 'adres_ekranu.g.dart';

/// Adres bieżącego ekranu. Menu i skróty desktopu oraz tytuł karty
/// przeglądarki stoją nad Navigatorem, więc o ekranie dowiadują się
/// od routera, a nie z drzewa widgetów.
@Riverpod(keepAlive: true)
class AdresEkranu extends _$AdresEkranu {
  @override
  Uri build() {
    final delegat = ref.watch(routerProvider).routerDelegate;
    // Router powiadamia też w trakcie budowania drzewa (np. przy pierwszej
    // trasie), a wtedy Riverpod nie pozwala zmieniać providerów. Nowy
    // adres zapisujemy więc zaraz po bieżącej pracy synchronicznej.
    void zmiana() => Future.microtask(() {
      if (ref.mounted) state = naWierzchu(delegat.currentConfiguration);
    });
    delegat.addListener(zmiana);
    ref.onDispose(() => delegat.removeListener(zmiana));
    return naWierzchu(delegat.currentConfiguration);
  }
}

/// Adres ekranu na wierzchu. Ekran dodany przez push (np. ustawienia) to
/// osobna lista dopasowań na końcu konfiguracji, z własnym adresem.
Uri naWierzchu(RouteMatchList konfiguracja) =>
    switch (konfiguracja.matches.lastOrNull) {
      ImperativeRouteMatch(:final matches) => matches.uri,
      _ => konfiguracja.uri,
    };

/// Projekt z adresu `/projekty/7…` albo null.
int? projektZAdresu(Uri adres) => switch (adres.pathSegments) {
  ['projekty', final id, ...] => int.tryParse(id),
  _ => null,
};

/// Otwarte zadanie z adresu `/projekty/7?zadanie=3` albo null.
int? zadanieZAdresu(Uri adres) => projektZAdresu(adres) == null
    ? null
    : int.tryParse(adres.queryParameters['zadanie'] ?? '');
