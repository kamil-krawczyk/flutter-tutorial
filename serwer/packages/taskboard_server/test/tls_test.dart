// Plik: packages/taskboard_server/test/tls_test.dart
@Tags(['tls'])
library;

import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:taskboard_server/src/http/security_headers.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late Directory certs;
  late HttpServer server;

  setUpAll(() async {
    // Wymaga openssl (moduł 4.1); certyfikaty powstają przy każdym przebiegu.
    certs = Directory.systemTemp.createTempSync('taskboard_certs');
    final result = await Process.run('bash', ['tool/certs.sh', certs.path]);
    expect(result.exitCode, 0, reason: '${result.stderr}');

    final context = SecurityContext()
      ..useCertificateChain('${certs.path}/server.crt')
      ..usePrivateKey('${certs.path}/server.key');
    server = await shelf_io.serve(
      testHandler(tls: true),
      'localhost',
      0,
      securityContext: context,
    );
  });

  tearDownAll(() async {
    await server.close(force: true);
    certs.deleteSync(recursive: true);
  });

  Future<HttpClientResponse> get(HttpClient client) async {
    final request = await client.getUrl(
      Uri.parse('https://localhost:${server.port}/health'),
    );
    return request.close();
  }

  test('klient ufający naszemu CA: 200 i HSTS', () async {
    final context = SecurityContext(withTrustedRoots: true)
      ..setTrustedCertificates('${certs.path}/ca.crt');
    final client = HttpClient(context: context);
    addTearDown(client.close);

    final response = await get(client);
    expect(response.statusCode, 200);
    expect(
      response.headers.value('strict-transport-security'),
      'max-age=31536000',
    );
    await response.drain<void>();
  });

  test('klient bez naszego CA odrzuca certyfikat', () async {
    final client = HttpClient();
    addTearDown(client.close);
    await expectLater(get(client), throwsA(isA<HandshakeException>()));
  });

  test('przekierowanie na HTTPS zachowuje ścieżkę i zapytanie', () async {
    final response = await redirectToHttps(8443)(
      Request('GET', Uri.parse('http://localhost:8080/api/info?x=1')),
    );
    expect(response.statusCode, 308);
    expect(response.headers['location'], 'https://localhost:8443/api/info?x=1');
  });
}
