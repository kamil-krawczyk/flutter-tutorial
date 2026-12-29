// Plik: packages/taskboard_server/test/chaos_test.dart
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:shelf/shelf.dart';
import 'package:taskboard_server/src/http/chaos.dart';
import 'package:test/test.dart';

import 'idempotency_test.dart' show ScriptedRandom;

void main() {
  Response ok(Request request) => Response.ok('ok');
  final request = Request('GET', Uri.parse('http://localhost/'));

  test(
    'CHAOS: pusta zmienna wyłącza, „fail” zwraca 503 przed wykonaniem',
    () async {
      expect(chaosFromEnvironment(null), isNull);
      expect(chaosFromEnvironment(''), isNull);
      var executed = false;
      final handler = chaosFromEnvironment('fail=1')!((request) {
        executed = true;
        return ok(request);
      });
      final response = await handler(request);
      expect(
        (response.statusCode, response.headers['retry-after']),
        (503, '1'),
      );
      expect(executed, isFalse);
    },
  );

  test('opóźnienie w wirtualnym czasie: 10 s bez czekania', () {
    fakeAsync((time) {
      Response? response;
      final handler = chaos(
        maxDelay: const Duration(seconds: 20),
        random: ScriptedRandom([0.5]), // połowa maksimum
      )(ok);
      Future.value(handler(request)).then((r) => response = r);

      time.elapse(const Duration(seconds: 9));
      expect(response, isNull);
      time.elapse(const Duration(seconds: 1));
      expect(response?.statusCode, 200);
    });
  });

  test('bez ustawień chaos niczego nie losuje', () async {
    final handler = chaos(random: _NoRandom())(ok);
    expect((await handler(request)).statusCode, 200);
  });
}

/// Losowanie, które wywraca test, jeśli ktoś z niego skorzysta.
class _NoRandom implements Random {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      fail('Nie powinno być losowania');
}
