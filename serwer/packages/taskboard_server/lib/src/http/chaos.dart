// Plik: packages/taskboard_server/lib/src/http/chaos.dart
import 'dart:math';

import 'package:shelf/shelf.dart';

/// TYLKO do ćwiczeń i testów: udaje zawodną sieć.
///
/// - [failRate]: część żądań dostaje `503` **przed** wykonaniem,
/// - [dropRate]: część żądań wykonuje się, ale odpowiedź „ginie”:
///   połączenie jest zamykane bez odpowiedzi, jak przy zerwanej sieci,
/// - [maxDelay]: losowe opóźnienie każdej odpowiedzi.
///
/// Działa tylko z `shelf_io` (przejęcie połączenia przez `hijack`).
Middleware chaos({
  double failRate = 0,
  double dropRate = 0,
  Duration maxDelay = Duration.zero,
  Random? random,
}) {
  final rng = random ?? Random();
  return (Handler inner) {
    return (Request request) async {
      if (maxDelay > Duration.zero) {
        await Future<void>.delayed(maxDelay * rng.nextDouble());
      }
      if (failRate > 0 && rng.nextDouble() < failRate) {
        return Response(503, body: 'chaos: 503', headers: {'retry-after': '1'});
      }
      final response = await inner(request);
      if (dropRate > 0 && rng.nextDouble() < dropRate) {
        // Operacja się wykonała (np. zadanie jest już w bazie), ale klient
        // nie dostanie odpowiedzi: zamykamy gniazdo bez słowa.
        request.hijack((channel) => channel.sink.close());
      }
      return response;
    };
  };
}

/// `CHAOS=fail=0.2,drop=0.2,delay=300` → middleware [chaos];
/// `null`, gdy zmienna jest pusta.
Middleware? chaosFromEnvironment(String? spec) {
  if (spec == null || spec.isEmpty) return null;
  final settings = {
    for (final part in spec.split(','))
      if (part.split('=') case [final name, final value])
        name.trim(): double.parse(value),
  };
  return chaos(
    failRate: settings['fail'] ?? 0,
    dropRate: settings['drop'] ?? 0,
    maxDelay: Duration(milliseconds: (settings['delay'] ?? 0).round()),
  );
}
