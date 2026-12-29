import 'dart:isolate';

import 'package:flutter/foundation.dart';

/// Przepis jako zwykła klasa Darta: jej nazwę zobaczymy w runtimeType.
class Przepis {
  const Przepis(this.nazwa);
  final String nazwa;
}

/// 2^53: powyżej tej granicy liczba zmiennoprzecinkowa JavaScriptu (double)
/// nie przechowuje już dokładnie każdej liczby całkowitej.
const int dwaDo53 = 9007199254740992;

/// Funkcja, która zawsze rzuca: jej nazwa powinna być w stosie wywołań.
Never rzucBlad() => throw StateError('brak składnika');

/// Pierwsza linia stosu wywołań, w której jest „rzucBlad”, albo pierwsza
/// niepusta linia, gdy nazwy funkcji w stosie nie ma.
String liniaStosu() {
  try {
    rzucBlad();
  } catch (_, stos) {
    final linie = stos
        .toString()
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty);
    return linie.firstWhere(
      (l) => l.contains('rzucBlad'),
      orElse: () => linie.isEmpty ? '' : linie.first,
    );
  }
}

/// Wynik wywołania, które może rzucić: wartość albo typ wyjątku.
Future<String> sprobuj(Future<Object?> Function() wywolanie) async {
  try {
    return '${await wywolanie()}';
  } catch (e) {
    return '${e.runtimeType}: $e';
  }
}

int _kwadrat(int x) => x * x;

/// Te same wyrażenia dają w maszynie wirtualnej, w JavaScripcie
/// i w WebAssembly różne wyniki. Klucz to wyrażenie, wartość to wynik.
Future<Map<String, String>> zbadajRoznice() async => {
  'dwaDo53 + 1': '${dwaDo53 + 1}',
  'identical(1, 1.0)': '${identical(1, 1.0)}',
  '1.0.toString()': 1.0.toString(),
  '(1.0 as Object) is int': '${(1.0 as Object) is int}',
  '~0': '${~0}',
  "bool.fromEnvironment('dart.library.html')":
      '${const bool.fromEnvironment('dart.library.html')}',
  'Przepis(…).runtimeType': '${const Przepis('zupa').runtimeType}',
  'catch (_, stos)': liniaStosu(),
  'compute(_kwadrat, 7)': await sprobuj(() => compute(_kwadrat, 7)),
  'Isolate.run(…)': await sprobuj(() => Isolate.run(() => _kwadrat(7))),
};
