import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tablica/domena/model.dart';
import 'package:tablica/domena/repozytoria.dart';
import 'package:tablica/sesja/sesja.dart';

/// Projekt do testów, bez JSON-a.
Project nowyProjekt(
  int id,
  String nazwa, [
  ProjectRole rola = ProjectRole.owner,
]) => Project(
  id: id,
  name: nazwa,
  createdAt: DateTime.utc(2026, 12, 14),
  role: rola,
);

/// Repozytorium projektów bez HTTP: zwraca [projekty] albo rzuca [blad].
/// Z [wstrzymaj] odpowiedź czeka, aż test wywoła [odpowiedz].
class RepozytoriumProjektowTestowe implements RepozytoriumProjektow {
  RepozytoriumProjektowTestowe(this.projekty, {this.wstrzymaj = false});

  List<Project> projekty;
  Exception? blad;
  bool wstrzymaj;

  /// Ile razy ktoś pobrał projekty.
  var pobrania = 0;

  final _czekajace = <Completer<void>>[];

  /// Kończy wszystkie wstrzymane pobrania.
  void odpowiedz() {
    for (final c in _czekajace) {
      c.complete();
    }
    _czekajace.clear();
  }

  @override
  Future<List<Project>> pobierzProjekty() async {
    pobrania++;
    if (wstrzymaj) {
      final czekaj = Completer<void>();
      _czekajace.add(czekaj);
      await czekaj.future;
    }
    if (blad case final blad?) throw blad;
    return projekty;
  }

  /// Członkowie każdego projektu, po e-mailu; nowy dostaje kolejne id.
  final czlonkowie = <String, Member>{};

  @override
  Future<List<Member>> pobierzCzlonkow(int projektId) async =>
      czlonkowie.values.toList();

  @override
  Future<void> ustawCzlonka(
    int projektId,
    String email,
    ProjectRole rola,
  ) async {
    if (!email.contains('@')) throw const NiepoprawneDane({'email'});
    final id = czlonkowie[email]?.userId ?? czlonkowie.length + 1;
    czlonkowie[email] = Member(userId: id, email: email, role: rola);
  }

  @override
  Future<void> usunCzlonka(int projektId, int uzytkownikId) async {
    final wlasciciele = czlonkowie.values.where(
      (c) => c.role == ProjectRole.owner,
    );
    if (wlasciciele.length == 1 && wlasciciele.single.userId == uzytkownikId) {
      throw const OstatniWlasciciel();
    }
    czlonkowie.removeWhere((_, c) => c.userId == uzytkownikId);
  }
}

/// Sesja bez serwera i bez magazynu: zaczyna od [poczatek], a logowanie
/// i wylogowanie tylko zmieniają stan.
class SesjaTestowa extends Sesja {
  SesjaTestowa([this.poczatek = const BrakSesji()]);

  final StanSesji poczatek;

  @override
  Future<StanSesji> build() async => poczatek;

  @override
  Future<void> zaloguj(String email, String haslo) async =>
      state = AsyncData(Zalogowany(email));

  @override
  Future<void> wyloguj() async => state = const AsyncData(BrakSesji());
}

/// Dziennik zdarzeń kontenera: który provider powstał, zmienił się
/// i zniknął. Zapisuje tylko providery o nazwach z [nazwy].
final class DziennikProviderow extends ProviderObserver {
  DziennikProviderow(this.nazwy);

  final Set<String> nazwy;
  final wpisy = <String>[];

  void _zapisz(ProviderObserverContext kontekst, String zdarzenie) {
    final nazwa = kontekst.provider.name ?? '';
    if (nazwy.contains(nazwa)) {
      final argument = kontekst.provider.argument;
      wpisy.add('$nazwa${argument == null ? '' : '($argument)'}: $zdarzenie');
    }
  }

  @override
  void didAddProvider(ProviderObserverContext kontekst, Object? wartosc) =>
      _zapisz(kontekst, 'utworzony');

  @override
  void didUpdateProvider(
    ProviderObserverContext kontekst,
    Object? poprzednia,
    Object? nowa,
  ) => _zapisz(kontekst, 'zmiana');

  @override
  void didUnmountProvider(ProviderObserverContext kontekst) =>
      _zapisz(kontekst, 'usunięty');
}
