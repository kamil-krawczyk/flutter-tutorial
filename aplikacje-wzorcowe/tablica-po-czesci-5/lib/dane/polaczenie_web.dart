import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import 'polaczenie.dart';

/// Przeglądarka: o zaufaniu do certyfikatów decyduje ona sama.
Polaczenie utworzPolaczenie(String zaufaneCa) =>
    (klient: http.Client(), otworzKanal: _otworzKanal);

/// Kanał, który się nie połączył, zamykamy bez kodu zamknięcia.
///
/// To także obejście błędu dart2wasm z Dart 3.14 (web 4.1): gdy jedyne
/// wywołanie z argumentem to close(1000) w LiveWatcher, kompilator uznaje,
/// że kod zamknięcia nigdy nie jest null, i psuje każde `close` bez
/// argumentów przekazane jako funkcja, także to w package:http przy
/// każdym POST. Wywołanie bez kodu pokazuje mu, że null jest możliwy.
WebSocketChannel _otworzKanal(Uri adres) {
  final kanal = WebSocketChannel.connect(adres);
  unawaited(kanal.ready.catchError((Object _) => kanal.sink.close()));
  return kanal;
}
