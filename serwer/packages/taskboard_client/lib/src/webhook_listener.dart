// Plik: packages/taskboard_client/lib/src/webhook_listener.dart
import 'dart:convert';
import 'dart:io';

import 'package:taskboard_shared/taskboard_shared.dart';

/// Odbiornik webhooków na `http://localhost:<port>/hook`: sprawdza
/// podpis, pomija powtórzone doręczenia i wypisuje powiadomienia.
/// [failFirst] pierwszych żądań dostaje `500` (do ćwiczeń z ponawianiem).
Future<void> listenForWebhooks(
  int port,
  String secret, {
  int failFirst = 0,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  print('Czekam na webhooki: http://localhost:$port/hook (Ctrl+C kończy)');
  final seen = <String>{};
  var received = 0;
  await for (final request in server) {
    final body = await utf8.decodeStream(request);
    final response = request.response;
    final delivery = request.headers.value(webhookDeliveryHeader) ?? '?';
    if (request.method != 'POST' || request.uri.path != '/hook') {
      response.statusCode = HttpStatus.notFound;
    } else if (!verifyWebhook(
      secret,
      request.headers.value(webhookSignatureHeader),
      body,
    )) {
      print('Odrzucono doręczenie $delivery: zły podpis');
      response.statusCode = HttpStatus.unauthorized;
    } else if (++received <= failFirst) {
      print('Doręczenie $delivery: udajemy awarię (500)');
      response.statusCode = HttpStatus.internalServerError;
    } else if (!seen.add(delivery)) {
      // Doręczenie „co najmniej raz”: to samo powiadomienie może przyjść
      // ponownie (np. nasza odpowiedź 204 nie dotarła do serwera).
      print('Doręczenie $delivery: powtórzenie, pomijam');
      response.statusCode = HttpStatus.noContent;
    } else {
      final event = jsonDecode(body) as Map<String, Object?>;
      print(
        'Doręczenie $delivery: ${event['event']} zadanie ${event['taskId']}'
        '${event['title'] == null ? '' : ' „${event['title']}”'}'
        ' (projekt ${event['projectId']}, autor ${event['actorId']})',
      );
      response.statusCode = HttpStatus.noContent;
    }
    await response.close();
  }
}

/// Plik z sekretem webhooka dla portu: obok kopii projektu (moduł 6.2).
File webhookSecretFile(int port) {
  final env = Platform.environment;
  final dir =
      env['TASKBOARD_REPLICA_DIR'] ?? env['HOME'] ?? env['USERPROFILE'] ?? '.';
  return File('$dir/.taskboard_webhook_$port.secret');
}
