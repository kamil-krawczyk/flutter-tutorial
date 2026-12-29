// Plik: packages/taskboard_app/lib/src/connection_web.dart
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import 'connection.dart';

/// W przeglądarce o zaufaniu do certyfikatu decyduje przeglądarka
/// (i system), a nie aplikacja: [trustedCa] nie ma tu zastosowania.
Connection createConnection(String trustedCa) =>
    (client: http.Client(), connect: WebSocketChannel.connect);
