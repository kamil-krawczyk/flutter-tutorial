import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'konfiguracja.dart';
// Import warunkowy jak w module 9.2 backendu: wersja z dart:io trafia
// do aplikacji tylko tam, gdzie dart:io istnieje (desktop).
import 'polaczenie_web.dart'
    if (dart.library.io) 'polaczenie_io.dart'
    as platforma;

part 'polaczenie.g.dart';

/// Klient HTTP dla TaskboardApi i funkcja otwierająca kanał WebSocket
/// dla LiveWatcher (moduł 2.6).
typedef Polaczenie = ({
  http.Client klient,
  WebSocketChannel Function(Uri) otworzKanal,
});

/// Jedno połączenie na całą aplikację, zamykane razem z kontenerem.
@Riverpod(keepAlive: true)
Polaczenie polaczenie(Ref ref) {
  final zaufaneCa = ref.watch(konfiguracjaProvider).zaufaneCa;
  final polaczenie = platforma.utworzPolaczenie(zaufaneCa);
  ref.onDispose(polaczenie.klient.close);
  return polaczenie;
}
