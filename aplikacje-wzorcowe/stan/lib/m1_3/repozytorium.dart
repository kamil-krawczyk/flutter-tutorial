import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../m1_2/zadanie.dart';

/// Błąd udawanego serwera. To Exception, więc Riverpod będzie go ponawiać.
class BladSerwera implements Exception {
  const BladSerwera();

  @override
  String toString() => 'BladSerwera: serwer nie odpowiada';
}

/// Udawany serwer zadań: dane w pamięci w postaci JSON, opóźnienie
/// i błędy z zadanym prawdopodobieństwem.
class RepozytoriumZadan {
  RepozytoriumZadan({
    this.opoznienie = const Duration(milliseconds: 800),
    this.szansaBledu = 0,
    Random? los,
  }) : _los = los ?? Random();

  final Duration opoznienie;

  /// Od 0 (nigdy nie zawodzi) do 1 (zawodzi zawsze).
  double szansaBledu;

  final Random _los;
  var _nastepneId = 4;
  final _wiersze = <Map<String, Object?>>[
    {'id': 1, 'title': 'Kupić mleko', 'done': false},
    {'id': 2, 'title': 'Napisać testy', 'done': true},
    {'id': 3, 'title': 'Umyć okna', 'done': false},
  ];

  /// Ile razy wywołano pobierz(). Tylko do obserwacji ponawiania.
  var liczbaPobran = 0;

  Future<void> _odpowiedz() async {
    await Future<void>.delayed(opoznienie);
    if (_los.nextDouble() < szansaBledu) throw const BladSerwera();
  }

  Future<List<Zadanie>> pobierz() async {
    liczbaPobran++;
    await _odpowiedz();
    return [for (final wiersz in _wiersze) Zadanie.fromJson(wiersz)];
  }

  Future<Zadanie> dodaj(String tytul) async {
    await _odpowiedz();
    final wiersz = {'id': _nastepneId++, 'title': tytul, 'done': false};
    _wiersze.add(wiersz);
    return Zadanie.fromJson(wiersz);
  }

  Future<Zadanie> przelacz(int id) async {
    await _odpowiedz();
    final wiersz = _wiersze.firstWhere((w) => w['id'] == id);
    wiersz['done'] = wiersz['done'] != true;
    return Zadanie.fromJson(wiersz);
  }

  Future<void> usun(int id) async {
    await _odpowiedz();
    _wiersze.removeWhere((w) => w['id'] == id);
  }
}

/// Szansa błędu z --dart-define=SZANSA_BLEDU=0.5; domyślnie 0,25.
double szansaBleduUruchomienia() =>
    double.tryParse(const String.fromEnvironment('SZANSA_BLEDU')) ?? 0.25;

final repozytoriumProvider = Provider<RepozytoriumZadan>((ref) {
  return RepozytoriumZadan(szansaBledu: szansaBleduUruchomienia());
});
