// Plik: packages/taskboard_server/lib/src/notify/notifier.dart
import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import 'devices.dart';

/// Jedno powiadomienie do wysłania na jedno urządzenie.
final class Delivery {
  /// Numer w kolejce: ten sam przy każdej próbie (odbiorca pomija
  /// powtórzenia po tym numerze).
  final int id;
  final int userId;
  final DeviceKind kind;
  final String address;
  final String secret;

  /// Treść powiadomienia (JSON).
  final String payload;

  const Delivery({
    required this.id,
    required this.userId,
    required this.kind,
    required this.address,
    required this.secret,
    required this.payload,
  });
}

/// Kanał powiadomień. [send] rzuca wyjątek, gdy się nie udało:
/// kolejka spróbuje ponownie później.
abstract interface class Notifier {
  Future<void> send(Delivery delivery);
}

/// Powiadomienia w plikach `<katalog>/user-<id>.jsonl`, po jednym w linii.
/// Do ćwiczeń i testów; w produkcji w tym miejscu byłby np. FCM.
class FileNotifier implements Notifier {
  final String directory;

  FileNotifier(this.directory);

  @override
  Future<void> send(Delivery delivery) async {
    await Directory(directory).create(recursive: true);
    await File('$directory/user-${delivery.userId}.jsonl').writeAsString(
      '${delivery.payload}\n',
      mode: FileMode.append,
      flush: true,
    );
  }
}

/// Klient HTTP dla webhooków: łączy się tylko z adresami publicznymi.
///
/// Sprawdzenie nazwy przy rejestracji nie wystarcza, bo właściciel domeny
/// może ją później skierować na `10.0.0.5` (*DNS rebinding*). Dlatego sami
/// rozwiązujemy nazwę i łączymy się z adresem, który sprawdziliśmy.
/// [allowLocalhost] dopuszcza też tę maszynę (ćwiczenia).
http.Client webhookClient({
  bool allowLocalhost = false,
  Future<List<InternetAddress>> Function(String host) lookup =
      InternetAddress.lookup,
}) {
  Future<Socket> open(Uri uri) async {
    final addresses = await lookup(uri.host);
    for (final ip in addresses) {
      if (!isPublicAddress(ip) && !(allowLocalhost && ip.isLoopback)) {
        throw SocketException('Niedozwolony adres webhooka', address: ip);
      }
    }
    for (final (i, ip) in addresses.indexed) {
      try {
        final socket = await Socket.connect(
          ip,
          uri.port,
          timeout: const Duration(seconds: 3),
        );
        // Certyfikat sprawdzamy dla nazwy z adresu webhooka, nie dla IP.
        return uri.isScheme('https')
            ? await SecureSocket.secure(socket, host: uri.host)
            : socket;
      } on SocketException {
        if (i == addresses.length - 1) rethrow; // to był ostatni adres
      }
    }
    throw SocketException('Nie znaleziono adresu ${uri.host}');
  }

  return IOClient(
    HttpClient()
      // Proxy ze zmiennych środowiska łączyłoby się za nas, bez kontroli.
      ..findProxy = ((_) => 'DIRECT')
      ..connectionFactory = (uri, _, _) async {
        // Najpierw `await`: błąd w przyszłości przekazanej do `fromSocket`,
        // na którą nikt jeszcze nie czeka, byłby nieobsłużony.
        final socket = await open(uri);
        return ConnectionTask.fromSocket(Future.value(socket), socket.destroy);
      },
  );
}

/// Webhook: `POST` z treścią powiadomienia, podpisany HMAC sekretem
/// urządzenia. Sukces to dowolny status `2xx`.
class WebhookNotifier implements Notifier {
  final http.Client _client;
  final Duration timeout;
  final DateTime Function() _now;

  WebhookNotifier(
    this._client, {
    this.timeout = const Duration(seconds: 10),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  @override
  Future<void> send(Delivery delivery) async {
    // Limit obejmuje całą wymianę, także treść odpowiedzi: odbiorca, który
    // nigdy jej nie kończy, wstrzymałby kolejkę.
    final expired = Completer<void>();
    final timer = Timer(timeout, expired.complete);
    try {
      await _post(delivery, expired.future).timeout(timeout);
    } finally {
      timer.cancel();
    }
  }

  Future<void> _post(Delivery delivery, Future<void> abort) async {
    final request =
        http.AbortableRequest(
            'POST',
            Uri.parse(delivery.address),
            abortTrigger: abort, // zamyka też połączenie
          )
          // Przekierowanie mogłoby poprowadzić żądanie pod adres, którego
          // nie sprawdziliśmy przy rejestracji (SSRF). dart:io i tak śledzi
          // przekierowania tylko dla GET i HEAD, ale nie zależymy od tego:
          // inna implementacja http.Client mogłaby zachować się inaczej.
          ..followRedirects = false
          ..headers.addAll({
            'content-type': 'application/json; charset=utf-8',
            webhookDeliveryHeader: '${delivery.id}',
            webhookSignatureHeader: signWebhook(
              delivery.secret,
              _now(),
              delivery.payload,
            ),
          })
          ..body = delivery.payload;
    final response = await _client.send(request);
    await response.stream.drain<void>();
    if (response.statusCode ~/ 100 != 2) {
      throw HttpException('Webhook odpowiedział ${response.statusCode}');
    }
  }
}
