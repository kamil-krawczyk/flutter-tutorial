// Plik: packages/taskboard_server/test/middleware_test.dart
import 'package:shelf/shelf.dart';
import 'package:taskboard_server/src/http/middleware.dart';
import 'package:test/test.dart';

void main() {
  group('requestId', () {
    late String? seenInHandler;

    Handler build() => const Pipeline()
        .addMiddleware(requestId(generate: () => 'nowy-id'))
        .addHandler((request) {
          seenInHandler = request.requestId;
          return Response.ok('ok');
        });

    Request get([Map<String, String> headers = const {}]) =>
        Request('GET', Uri.parse('http://localhost/'), headers: headers);

    test('generuje identyfikator, gdy go brak', () async {
      final response = await build()(get());
      expect(seenInHandler, 'nowy-id');
      expect(response.headers[requestIdHeader], 'nowy-id');
    });

    test('zachowuje poprawny identyfikator z żądania', () async {
      final response = await build()(get({requestIdHeader: 'abc-123'}));
      expect(seenInHandler, 'abc-123');
      expect(response.headers[requestIdHeader], 'abc-123');
    });

    test('odrzuca identyfikator w złym formacie', () async {
      final response = await build()(
        get({requestIdHeader: 'abc\nFAŁSZYWY WPIS W LOGU'}),
      );
      expect(response.headers[requestIdHeader], 'nowy-id');
    });
  });

  test('serverTiming dodaje nagłówek z czasem w ms', () async {
    final handler = const Pipeline()
        .addMiddleware(serverTiming())
        .addHandler((request) => Response.ok('ok'));
    final response = await handler(
      Request('GET', Uri.parse('http://localhost/')),
    );
    expect(response.headers['server-timing'], matches(r'^app;dur=\d+\.\d$'));
  });
}
