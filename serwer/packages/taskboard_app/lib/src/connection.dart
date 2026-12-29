// Plik: packages/taskboard_app/lib/src/connection.dart
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

// Import warunkowy: w przeglądarce nie ma dart:io, więc wersja dla VM
// (desktop) trafia do aplikacji tylko tam, gdzie dart:io istnieje.
import 'connection_web.dart'
    if (dart.library.io) 'connection_io.dart'
    as platform;

/// Jak aplikacja łączy się z serwerem: klient HTTP dla `TaskboardApi`
/// i funkcja otwierająca WebSocket dla `LiveWatcher`.
typedef Connection = ({
  http.Client client,
  WebSocketChannel Function(Uri) connect,
});

/// [trustedCa]: certyfikat lokalnego CA (PEM) z modułu 4.1. Na desktopie
/// aplikacja ufa mu sama; przeglądarka korzysta z zaufania systemu.
Connection createConnection({String trustedCa = ''}) =>
    platform.createConnection(trustedCa);
