// Co zajmuje miejsce w main.dart.js: pakiety w każdym pliku wyniku.
// Plik .info.json powstaje przy flutter build web --dump-info.
// Użycie: dart run tool/rozmiar.dart build/web/main.dart.js.info.json [ile=8]
import 'dart:convert';
import 'dart:io';

void main(List<String> argumenty) {
  final info =
      jsonDecode(File(argumenty[0]).readAsStringSync()) as Map<String, dynamic>;
  final ile = int.parse(argumenty.elementAtOrNull(1) ?? '8');
  final elementy = info['elements'] as Map<String, dynamic>;

  // Rozmiar każdego elementu najwyższego poziomu (klasy, funkcji, pola)
  // dopisany do pakietu jego biblioteki i do pliku, w którym wylądował.
  final rozmiary = <String, Map<String, int>>{};
  for (final biblioteka in (elementy['library'] as Map).values) {
    final pakiet = nazwaPakietu(biblioteka['canonicalUri'] as String);
    for (final String id in biblioteka['children']) {
      final rodzaj = id.substring(0, id.indexOf('/'));
      final element = elementy[rodzaj]?[id.substring(rodzaj.length + 1)];
      if (element == null) continue;
      final plik = rozmiary.putIfAbsent(
        element['outputUnit'] as String,
        () => {},
      );
      plik[pakiet] = (plik[pakiet] ?? 0) + (element['size'] as int);
    }
  }

  for (final plik in info['outputUnits'] as List) {
    stdout.writeln('${plik['filename']}: ${plik['size']} B');
    final pakiety = (rozmiary[plik['id']] ?? {}).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final MapEntry(:key, :value) in pakiety.take(ile)) {
      stdout.writeln('  ${value.toString().padLeft(9)}  $key');
    }
  }
}

/// package:drift/src/x.dart → package:drift, dart:core → dart:core,
/// a pliki spoza pakietów (punkt wejścia z .dart_tool) → (inne).
String nazwaPakietu(String adres) {
  if (adres.startsWith('package:') || adres.startsWith('dart:')) {
    return adres.split('/').first;
  }
  return '(inne)';
}
