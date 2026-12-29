// Plik: packages/taskboard_client/lib/src/live.dart
import 'dart:io';

import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Połączenie WebSocket pod adres [uri] (np. z `liveUri` ze wspólnego
/// pakietu); z [caFile] ufa też certyfikatom tego CA.
WebSocketChannel connectLive(Uri uri, {String? caFile}) {
  HttpClient? client;
  if (caFile != null) {
    client = HttpClient(
      context: SecurityContext(withTrustedRoots: true)
        ..setTrustedCertificates(caFile),
    );
  }
  return IOWebSocketChannel.connect(uri, customClient: client);
}
