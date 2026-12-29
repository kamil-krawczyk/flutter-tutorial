// Plik: packages/taskboard_server/test/forwarded_test.dart
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:taskboard_server/src/http/forwarded.dart';
import 'package:test/test.dart';

void main() {
  /// Serwer, który odsyła adres klienta, za [forwardedFor] z [trusted].
  Future<String> clientAddress(Set<String> trusted, {String? header}) async {
    final server = await shelf_io.serve(
      forwardedFor(trusted)(
        (Request request) => Response.ok(request.clientAddress),
      ),
      // Jawnie IPv4: `localhost` bywa rozwiązywany na ::1, a test sprawdza
      // dokładny adres połączenia.
      InternetAddress.loopbackIPv4,
      0,
    );
    addTearDown(() => server.close(force: true));
    final request = await HttpClient().get('127.0.0.1', server.port, '/');
    if (header != null) {
      request.headers.set('x-forwarded-for', header);
    }
    final response = await request.close();
    return response.transform(const SystemEncoding().decoder).join();
  }

  test('bez zaufanych proxy nagłówek jest ignorowany', () async {
    expect(await clientAddress({}, header: '203.0.113.7'), '127.0.0.1');
  });

  test('od zaufanego proxy: adres klienta z nagłówka', () async {
    expect(
      await clientAddress({'127.0.0.1'}, header: '203.0.113.7'),
      '203.0.113.7',
    );
  });

  test(
    'adres wpisany przez klienta na początku łańcucha nie przejdzie',
    () async {
      // Klient wysłał „X-Forwarded-For: 10.0.0.1”, a nasze proxy dopisało
      // jego prawdziwy adres na końcu.
      expect(
        await clientAddress({'127.0.0.1'}, header: '10.0.0.1, 203.0.113.7'),
        '203.0.113.7',
      );
    },
  );

  test('kilka naszych proxy po kolei', () async {
    expect(
      await clientAddress({
        '127.0.0.1',
        '10.0.0.2',
      }, header: '203.0.113.7, 10.0.0.2'),
      '203.0.113.7',
    );
  });
}
