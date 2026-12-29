// Plik: packages/taskboard_server/test/etag_test.dart
import 'package:shelf/shelf.dart';
import 'package:taskboard_server/src/http/etag.dart';
import 'package:test/test.dart';

void main() {
  final handler = const Pipeline()
      .addMiddleware(conditionalGet())
      .addHandler((request) => Response.ok('{"status":"ok"}'));

  Future<Response> get([Map<String, String> headers = const {}]) async =>
      handler(Request('GET', Uri.parse('http://localhost/'), headers: headers));

  test('dodaje etag i zachowuje treść', () async {
    final response = await get();
    expect(response.headers['etag'], matches(r'^W/"[0-9a-f]{16}"$'));
    expect(await response.readAsString(), '{"status":"ok"}');

    // Duża odpowiedź przechodzi strumieniem, bez wczytywania do pamięci.
    final large = await conditionalGet()(
      (request) => Response.ok(List.filled(maxEtagBytes + 1, 0)),
    )(Request('GET', Uri.parse('http://localhost/')));
    expect(large.headers['etag'], isNull);
    expect(large.contentLength, maxEtagBytes + 1);
  });

  test('ten sam etag w if-none-match daje 304 bez treści', () async {
    final etag = (await get()).headers['etag']!;
    final response = await get({'if-none-match': etag});
    expect(response.statusCode, 304);
    expect(response.headers['etag'], etag);
    expect(await response.readAsString(), isEmpty);
  });

  test('inny etag daje pełną odpowiedź', () async {
    final response = await get({'if-none-match': 'W/"inny"'});
    expect(response.statusCode, 200);
  });

  test('POST nie dostaje etagu', () async {
    final response = await handler(
      Request('POST', Uri.parse('http://localhost/')),
    );
    expect(response.headers['etag'], isNull);
  });
}
