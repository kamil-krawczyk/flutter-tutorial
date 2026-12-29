import 'dart:async';
import 'dart:convert';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import 'preferencje.dart';

part 'tokeny.g.dart';

/// TokenStore dla TaskboardApi: tokeny w pamięci i w preferencjach,
/// więc sesja przetrwa ponowne uruchomienie aplikacji.
class MagazynTokenow implements TokenStore {
  MagazynTokenow(this._preferencje);

  static const klucz = 'tokeny';

  final SharedPreferencesAsync _preferencje;
  final _usuniete = StreamController<void>.broadcast();
  TokenPair? _tokeny;
  var _wczytane = false;

  /// Zdarzenie przy każdym usunięciu tokenów: po wylogowaniu albo gdy
  /// TaskboardApi nie zdołał ich odświeżyć (sesja się skończyła).
  Stream<void> get usuniete => _usuniete.stream;

  @override
  Future<TokenPair?> read() async {
    if (_wczytane) return _tokeny;
    final json = await _preferencje.getString(klucz);
    // W czasie odczytu mógł przyjść zapis: on jest nowszy.
    if (!_wczytane) {
      _tokeny = _zJsona(json);
      _wczytane = true;
    }
    return _tokeny;
  }

  /// Uszkodzony albo nieznany zapis traktujemy jak brak tokenów.
  static TokenPair? _zJsona(String? json) {
    if (json == null) return null;
    try {
      return switch (jsonDecode(json)) {
        final Map<String, Object?> mapa => TokenPair.fromJson(mapa),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> write(TokenPair? tokeny) async {
    _tokeny = tokeny;
    _wczytane = true;
    if (tokeny == null) {
      await _preferencje.remove(klucz);
      _usuniete.add(null);
    } else {
      await _preferencje.setString(klucz, jsonEncode(tokeny.toJson()));
    }
  }

  void zamknij() => _usuniete.close();
}

@Riverpod(keepAlive: true)
MagazynTokenow magazynTokenow(Ref ref) {
  final magazyn = MagazynTokenow(ref.watch(preferencjeProvider));
  ref.onDispose(magazyn.zamknij);
  return magazyn;
}
