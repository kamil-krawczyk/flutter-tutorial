// Plik: packages/taskboard_server/tool/coverage_summary.dart
import 'dart:io';

/// Podsumowanie `coverage/lcov.info`: pokrycie linii w każdym pliku
/// `lib/`, od najsłabiej pokrytych. Z nazwą pliku jako argumentem
/// wypisuje numery niepokrytych linii tego pliku.
///
///   dart run coverage:test_with_coverage
///   dart run tool/coverage_summary.dart [lib/src/http/chaos.dart]
void main(List<String> args) {
  final lcov = File('coverage/lcov.info');
  if (!lcov.existsSync()) {
    stderr.writeln(
      'Brak coverage/lcov.info: dart run coverage:test_with_coverage',
    );
    exitCode = 1;
    return;
  }
  final root = '${Directory.current.path}/';
  final files = <String, Map<int, int>>{}; // plik → linia → liczba wykonań
  Map<int, int>? current;
  for (final line in lcov.readAsLinesSync()) {
    if (line.startsWith('SF:')) {
      current = files[line.substring(3).replaceFirst(root, '')] = {};
    } else if (line.startsWith('DA:')) {
      final [number, hits] = line
          .substring(3)
          .split(',')
          .map(int.parse)
          .toList();
      current![number] = hits;
    }
  }

  if (args case [final path]) {
    final lines = files[path];
    if (lines == null) {
      stderr.writeln('Brak danych dla $path');
      exitCode = 1;
      return;
    }
    final missed = [
      for (final MapEntry(:key, :value) in lines.entries)
        if (value == 0) key,
    ];
    print('Niepokryte linie $path: ${missed.join(', ')}');
    return;
  }

  final rows = [
    for (final MapEntry(key: path, value: lines) in files.entries)
      (path, lines.values.where((hits) => hits > 0).length, lines.length),
  ]..sort((a, b) => (a.$2 / a.$3).compareTo(b.$2 / b.$3));
  var covered = 0, total = 0;
  for (final (path, hit, all) in rows) {
    covered += hit;
    total += all;
    print(
      '${(100 * hit / all).toStringAsFixed(1).padLeft(6)}%  ${'$hit/$all'.padLeft(9)}  $path',
    );
  }
  print(
    '${(100 * covered / total).toStringAsFixed(1).padLeft(6)}%  ${'$covered/$total'.padLeft(9)}  razem',
  );
}
