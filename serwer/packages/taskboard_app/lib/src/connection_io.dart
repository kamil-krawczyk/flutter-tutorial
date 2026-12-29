// Plik: packages/taskboard_app/lib/src/connection_io.dart
import 'dart:convert';
import 'dart:io';

import 'package:http/io_client.dart';
import 'package:web_socket_channel/io.dart';

import 'connection.dart';

Connection createConnection(String trustedCa) {
  HttpClient httpClient() {
    if (trustedCa.isEmpty) return HttpClient();
    final context = SecurityContext(withTrustedRoots: true)
      ..setTrustedCertificatesBytes(utf8.encode(trustedCa));
    return HttpClient(context: context);
  }

  return (
    client: IOClient(httpClient()),
    // LiveWatcher łączy się domyślnie przez WebSocketChannel.connect,
    // który nie zna naszego CA: podajemy własne połączenie.
    connect: (Uri uri) =>
        IOWebSocketChannel.connect(uri, customClient: httpClient()),
  );
}
