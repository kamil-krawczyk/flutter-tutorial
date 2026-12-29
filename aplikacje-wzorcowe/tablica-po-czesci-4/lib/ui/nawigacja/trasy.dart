import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../dane/wersja.dart';
import '../../sesja/sesja.dart';
import '../czlonkowie/ekran_czlonkow.dart';
import '../logowanie/ekran_logowania.dart';
import '../projekty/ekran_projektow.dart';
import '../serwer/ekran_serwera.dart';
import '../ustawienia/ekran_ustawien.dart';
import '../zadania/ekran_zadan.dart';
import 'ekrany.dart';

part 'trasy.g.dart';

/// Jeden router na całą aplikację. Przekierowania zależą od sesji.
@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  // Most do go_routera: router słucha Listenable, a ten dostaje każdy
  // nowy stan sesji.
  final sesja = ValueNotifier<AsyncValue<StanSesji>>(const AsyncLoading());
  ref.listen(
    sesjaProvider,
    (_, stan) => sesja.value = stan,
    fireImmediately: true,
  );
  // Tak samo dla odrzuconej wersji aplikacji (moduł 2.4).
  final aktualizacja = ValueNotifier(false);
  ref.listen(
    wymaganaAktualizacjaProvider,
    (_, wymagana) => aktualizacja.value = wymagana,
    fireImmediately: true,
  );
  final router = GoRouter(
    refreshListenable: Listenable.merge([sesja, aktualizacja]),
    redirect: (context, state) => przekierowanie(
      sesja.value,
      state.uri,
      wymaganaAktualizacja: aktualizacja.value,
    ),
    routes: [
      GoRoute(path: '/', redirect: (_, _) => '/projekty'),
      GoRoute(path: '/start', builder: (_, _) => const EkranStartu()),
      GoRoute(
        path: '/aktualizacja',
        builder: (_, _) => const EkranAktualizacji(),
      ),
      GoRoute(
        path: '/logowanie',
        builder: (_, _) => const EkranLogowania(),
        routes: [
          GoRoute(path: 'serwer', builder: (_, _) => const EkranSerwera()),
        ],
      ),
      GoRoute(path: '/ustawienia', builder: (_, _) => const EkranUstawien()),
      GoRoute(
        path: '/projekty',
        builder: (_, _) => const EkranProjektow(),
        routes: [
          GoRoute(
            path: r':id(\d+)',
            // Otwarte zadanie w parametrze zapytania: ta sama trasa, więc
            // ta sama strona. Zmiana zadania tylko ją przebudowuje.
            builder: (_, state) => EkranZadan(
              projektId: int.parse(state.pathParameters['id']!),
              zadanieId: int.tryParse(
                state.uri.queryParameters['zadanie'] ?? '',
              ),
            ),
            routes: [
              GoRoute(
                path: 'czlonkowie',
                builder: (_, state) => EkranCzlonkow(
                  projektId: int.parse(state.pathParameters['id']!),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (_, state) => EkranNieZnaleziono(adres: state.uri),
  );
  ref.onDispose(() {
    router.dispose();
    sesja.dispose();
    aktualizacja.dispose();
  });
  return router;
}

/// Dokąd przekierować przy danym stanie sesji; null: zostań pod [adres].
/// Odrzucona wersja aplikacji ([wymaganaAktualizacja]) wygrywa ze wszystkim.
String? przekierowanie(
  AsyncValue<StanSesji> sesja,
  Uri adres, {
  bool wymaganaAktualizacja = false,
}) {
  final sciezka = adres.path;
  if (wymaganaAktualizacja) {
    return sciezka == '/aktualizacja' ? null : '/aktualizacja';
  }
  final wejscie = sciezka == '/start' || sciezka.startsWith('/logowanie');
  // Dokąd użytkownik chciał trafić: zapamiętane w ?dalej= albo tutaj.
  final dalej = adres.queryParameters['dalej'] ?? (wejscie ? null : '$adres');
  final stan = sesja.hasError ? const BrakSesji() : sesja.value;
  // Ustawienia są dostępne z sesją i bez niej (np. język przed logowaniem).
  if (stan != null && sciezka == '/ustawienia') return null;
  return switch (stan) {
    // Sesja jeszcze się wczytuje z magazynu.
    null => sciezka == '/start' ? null : _zCelem('/start', dalej),
    Zalogowany() => wejscie ? _wewnetrzny(dalej) ?? '/projekty' : null,
    BrakSesji() || SesjaWygasla() =>
      sciezka.startsWith('/logowanie') ? null : _zCelem('/logowanie', dalej),
  };
}

String _zCelem(String sciezka, String? dalej) => Uri(
  path: sciezka,
  queryParameters: dalej == null ? null : {'dalej': dalej},
).toString();

/// Tylko adres w aplikacji: `?dalej=https://…` nie wyprowadzi nikogo na
/// zewnątrz.
String? _wewnetrzny(String? adres) =>
    adres != null && adres.startsWith('/') && !adres.startsWith('//')
    ? adres
    : null;
