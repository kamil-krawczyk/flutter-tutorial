// Plik: packages/taskboard_server/test/oidc_test.dart
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shelf/shelf.dart';
import 'package:taskboard_idp/taskboard_idp.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:test/test.dart';

import 'accounts_test.dart' show tokenFrom;
import 'client_test.dart' show clientFor;
import 'helpers.dart';

final issuer = Uri.parse('https://idp.test');

String b64(Object json) =>
    base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');

void main() {
  late DevIdentityProvider idp;
  late OidcVerifier verifier;
  late int jwksFetches;
  var clock = DateTime.utc(2026, 12, 3, 12);

  setUp(() {
    clock = DateTime.utc(2026, 12, 3, 12);
    idp = DevIdentityProvider(issuer, now: () => clock);
    jwksFetches = 0;
    final provider = clientFor(idp.handler);
    verifier = OidcVerifier(
      issuer: issuer,
      audience: 'taskboard',
      now: () => clock,
      client: MockClient((request) async {
        if (request.url.path == '/jwks.json') jwksFetches++;
        return http.Response.fromStream(
          await provider.send(http.Request(request.method, request.url)),
        );
      }),
    );
  });

  String token({String aud = 'taskboard', bool verified = true}) =>
      idp.issueIdToken(
        email: 'Ola@Example.com',
        audience: aud,
        emailVerified: verified,
      );

  group('weryfikacja ID tokenu', () {
    test('poprawny token: tożsamość z dostawcy', () async {
      final identity = await verifier.verify(token());
      expect(identity?.issuer, '$issuer');
      expect(identity?.email, 'Ola@Example.com');
      expect(identity?.emailVerified, isTrue);
      expect(identity?.subject, hasLength(20));
    });

    test('token dla innej aplikacji (aud)', () async {
      expect(await verifier.verify(token(aud: 'inna-aplikacja')), isNull);
    });

    test('token innego wystawcy z innym kluczem', () async {
      final other = DevIdentityProvider(Uri.parse('https://zly.test'));
      final foreign = other.issueIdToken(
        email: 'ola@example.com',
        audience: 'taskboard',
      );
      expect(await verifier.verify(foreign), isNull);
    });

    test('wygasły token', () async {
      final t = token();
      clock = clock.add(const Duration(minutes: 10));
      expect(await verifier.verify(t), isNull);
    });

    test('zmienione dane unieważniają podpis', () async {
      final parts = token().split('.');
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      ) as Map<String, Object?>;
      claims['email'] = 'szef@example.com';
      final forged = '${parts[0]}.${b64(claims)}.${parts[2]}';
      expect(await verifier.verify(forged), isNull);
    });

    test('podmiana algorytmu na HS256 jest odrzucana', () async {
      final parts = token().split('.');
      final header = b64({'alg': 'HS256', 'kid': 'klucz-1'});
      expect(await verifier.verify('$header.${parts[1]}.${parts[2]}'), isNull);
    });

    test('rotacja kluczy: nowy kid powoduje ponowne pobranie JWKS', () async {
      expect(await verifier.verify(token()), isNotNull);
      clock = clock.add(const Duration(minutes: 2));
      idp.rotateKey();
      expect(await verifier.verify(token()), isNotNull);
      expect(jwksFetches, 2);
    });

    test('nieznane kid nie zasypuje dostawcy żądaniami', () async {
      // Równoczesne logowania tuż po starcie: jedno wspólne pobranie.
      expect(
        await [for (var i = 0; i < 5; i++) verifier.verify(token())].wait,
        everyElement(isNotNull),
      );
      final parts = token().split('.');
      for (var i = 0; i < 5; i++) {
        final header = b64({'alg': 'RS256', 'kid': 'nieznany-$i'});
        expect(
          await verifier.verify('$header.${parts[1]}.${parts[2]}'),
          isNull,
        );
      }
      expect(jwksFetches, 1);
    });
  });

  group('POST /api/auth/oidc', () {
    late Handler handler;
    late MemoryMailer mailer;

    setUp(() {
      mailer = MemoryMailer();
      handler = testHandler(oidc: verifier, mailer: mailer);
    });

    Future<(int, Map<String, Object?>?)> post(
      String path,
      Map<String, Object?> body,
    ) async {
      final response = await handler(
        Request(
          'POST',
          Uri.parse('http://localhost/api/auth/$path'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode(body),
        ),
      );
      final text = await response.readAsString();
      return (
        response.statusCode,
        text.isEmpty ? null : jsonDecode(text) as Map<String, Object?>,
      );
    }

    test('nowe konto, a potem ten sam użytkownik', () async {
      final (status, tokens) = await post('oidc', {'idToken': token()});
      expect(status, 200);
      expect(tokens, contains('accessToken'));
      expect((await post('oidc', {'idToken': token()})).$1, 200);
    });

    test('konto bez hasła: logowanie hasłem się nie udaje', () async {
      await post('oidc', {'idToken': token()});
      final (status, _) = await post('login', {
        'email': 'ola@example.com',
        'password': '!',
      });
      expect(status, 401);
    });

    test('potwierdzony adres łączy się z istniejącym kontem', () async {
      await post('register', {
        'email': 'ola@example.com',
        'password': 'hasło oli 123',
      });
      await post('verify-email', {'token': tokenFrom(mailer)});
      expect((await post('oidc', {'idToken': token()})).$1, 200);
      // Hasło nadal działa: to jedno konto z dwiema metodami logowania.
      final (status, _) = await post('login', {
        'email': 'ola@example.com',
        'password': 'hasło oli 123',
      });
      expect(status, 200);
    });

    test(
      'konto założone przez kogoś innego na ten adres traci hasło',
      () async {
        // Atakujący rejestruje cudzy adres, ale nie może go potwierdzić.
        const attacker = {
          'email': 'ola@example.com',
          'password': 'hasło złego 1',
        };
        await post('register', attacker);
        final (_, old) = await post('login', attacker);

        expect((await post('oidc', {'idToken': token()})).$1, 200);
        expect((await post('login', attacker)).$1, 401);
        final refresh = {'refreshToken': old!['refreshToken']};
        expect((await post('refresh', refresh)).$1, 401);
        final link = {'token': tokenFrom(mailer)};
        expect((await post('verify-email', link)).$1, 400);
      },
    );

    test('niepotwierdzony adres nie przejmuje istniejącego konta', () async {
      await post('register', {
        'email': 'ola@example.com',
        'password': 'hasło oli 123',
      });
      final (status, body) = await post('oidc', {
        'idToken': token(verified: false),
      });
      expect(status, 401);
      expect(body!['detail'], 'Dostawca nie potwierdził adresu e-mail');
    });
  });
}
