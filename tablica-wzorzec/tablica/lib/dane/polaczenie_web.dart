import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import 'polaczenie.dart';

/// Przeglądarka: o zaufaniu do certyfikatów decyduje ona sama.
Polaczenie utworzPolaczenie(String zaufaneCa) =>
    (klient: http.Client(), otworzKanal: WebSocketChannel.connect);
