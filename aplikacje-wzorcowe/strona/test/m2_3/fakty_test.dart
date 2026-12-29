@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;
import 'package:strona/m2_3/klient_web.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  test('http.Client() w przeglądarce to BrowserClient', () {
    final klient = http.Client();
    addTearDown(klient.close);
    expect(klient, isA<BrowserClient>());
    expect((klient as BrowserClient).withCredentials, isFalse);
  });

  test('klient z ciasteczkami ma credentials: include', () {
    final klient = klientZCiasteczkami();
    addTearDown(klient.close);
    expect((klient as BrowserClient).withCredentials, isTrue);
  });

  test('brak serwera: ClientException „Failed to fetch”', () async {
    final klient = http.Client();
    addTearDown(klient.close);
    await expectLater(
      klient.get(Uri.parse('http://localhost:8099/api/info')),
      throwsA(
        isA<http.ClientException>().having(
          (e) => e.message,
          'message',
          'Failed to fetch',
        ),
      ),
    );
  });

  test(
    'brak serwera WebSocket: ready rzuca WebSocketChannelException',
    () async {
      final kanal = WebSocketChannel.connect(
        Uri.parse('ws://localhost:8099/api/live'),
      );
      await expectLater(
        kanal.ready,
        throwsA(
          isA<WebSocketChannelException>().having(
            (e) => e.message,
            'message',
            'WebSocketException: Failed to connect WebSocket',
          ),
        ),
      );
    },
  );
}
