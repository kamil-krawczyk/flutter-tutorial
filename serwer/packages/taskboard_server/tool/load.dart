// Plik: packages/taskboard_server/tool/load.dart
import 'dart:io';

/// Prosty generator obciążenia: [concurrency] klientów przez [seconds]
/// sekund wysyła `GET` pod adres, każdy po zakończeniu poprzedniego.
///
/// ```
/// dart run tool/load.dart <adres> [współbieżność] [sekundy] [token]
/// ```
Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('Użycie: dart run tool/load.dart <adres> [32] [5] [token]');
    exitCode = 64;
    return;
  }
  final url = Uri.parse(args[0]);
  final concurrency = args.length > 1 ? int.parse(args[1]) : 32;
  final duration = Duration(seconds: args.length > 2 ? int.parse(args[2]) : 5);
  final token = args.length > 3 ? args[3] : null;

  final client = HttpClient()..maxConnectionsPerHost = concurrency;
  final latencies = <int>[]; // mikrosekundy
  var errors = 0;
  final deadline = DateTime.now().add(duration);

  Future<void> worker() async {
    while (DateTime.now().isBefore(deadline)) {
      final stopwatch = Stopwatch()..start();
      try {
        final request = await client.getUrl(url);
        if (token != null) {
          request.headers.set('authorization', 'Bearer $token');
        }
        final response = await request.close();
        await response.drain<void>();
        if (response.statusCode == 200) {
          latencies.add(stopwatch.elapsedMicroseconds);
        } else {
          errors++;
        }
      } on IOException {
        errors++;
      }
    }
  }

  final total = Stopwatch()..start();
  await Future.wait([for (var i = 0; i < concurrency; i++) worker()]);
  total.stop();
  client.close(force: true);

  latencies.sort();
  String ms(double q) => latencies.isEmpty
      ? '-'
      : (latencies[(q * (latencies.length - 1)).round()] / 1000)
            .toStringAsFixed(1);
  final perSecond = latencies.length / (total.elapsedMilliseconds / 1000);
  print(
    '${perSecond.round()} żądań/s  p50 ${ms(0.5)} ms  p99 ${ms(0.99)} ms  '
    'błędów: $errors',
  );
}
