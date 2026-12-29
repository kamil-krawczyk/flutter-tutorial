// Plik: packages/taskboard_idp/lib/src/provider.dart
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'rsa.dart';

/// Minimalny dostawca tożsamości w stylu OpenID Connect — do ćwiczeń.
///
/// Udostępnia to, czego potrzebuje serwer weryfikujący ID tokeny: dokument
/// discovery i klucze publiczne (JWKS). Zamiast prawdziwego logowania
/// (formularz, Authorization Code + PKCE) ma skrót `POST /dev/login`, który
/// od razu zwraca podpisany ID token dla podanego adresu.
class DevIdentityProvider {
  final Uri issuer;
  final DateTime Function() _now;
  final _keys = <String, AsymmetricKeyPair<RSAPublicKey, RSAPrivateKey>>{};
  late String _currentKid;
  var _generation = 0;

  DevIdentityProvider(this.issuer, {DateTime Function()? now})
    : _now = now ?? (() => DateTime.now().toUtc()) {
    rotateKey();
  }

  /// Nowy klucz podpisujący. Stary zostaje w JWKS, żeby tokeny wydane
  /// wcześniej dało się jeszcze zweryfikować (tak robią prawdziwi dostawcy).
  void rotateKey() {
    _currentKid = 'klucz-${++_generation}';
    _keys[_currentKid] = generateRsaKeyPair();
  }

  Map<String, Object?> discovery() => {
    'issuer': '$issuer',
    'jwks_uri': '${issuer.resolve('/jwks.json')}',
    'id_token_signing_alg_values_supported': ['RS256'],
  };

  Map<String, Object?> jwks() => {
    'keys': [
      for (final MapEntry(key: kid, value: pair) in _keys.entries)
        publicKeyToJwk(pair.publicKey, kid),
    ],
  };

  /// Podpisany ID token (JWT RS256) dla [email] i aplikacji [audience].
  String issueIdToken({
    required String email,
    required String audience,
    bool emailVerified = true,
    Duration ttl = const Duration(minutes: 5),
  }) {
    final now = _now();
    final header = {'alg': 'RS256', 'typ': 'JWT', 'kid': _currentKid};
    final claims = {
      'iss': '$issuer',
      // Stały identyfikator użytkownika u dostawcy — NIE adres e-mail,
      // który użytkownik może zmienić.
      'sub': sha256.convert(utf8.encode(email)).toString().substring(0, 20),
      'aud': audience,
      'email': email,
      'email_verified': emailVerified,
      'iat': now.millisecondsSinceEpoch ~/ 1000,
      'exp': now.add(ttl).millisecondsSinceEpoch ~/ 1000,
    };
    final input = '${_encode(header)}.${_encode(claims)}';
    final signature = rs256Sign(
      _keys[_currentKid]!.privateKey,
      utf8.encode(input),
    );
    return '$input.${_b64(signature)}';
  }

  Handler get handler {
    final json = {'content-type': 'application/json'};
    return (Router()
          ..get(
            '/.well-known/openid-configuration',
            (Request r) => Response.ok(jsonEncode(discovery()), headers: json),
          )
          ..get(
            '/jwks.json',
            (Request r) => Response.ok(jsonEncode(jwks()), headers: json),
          )
          ..post('/dev/login', (Request request) async {
            final body = jsonDecode(await request.readAsString());
            if (body case {'email': String email, 'audience': String aud}) {
              final token = issueIdToken(
                email: email,
                audience: aud,
                emailVerified: body['email_verified'] != false,
              );
              return Response.ok(
                jsonEncode({'id_token': token}),
                headers: json,
              );
            }
            return Response.badRequest(body: 'Oczekiwano email i audience');
          }))
        .call;
  }

  static String _encode(Object json) => _b64(utf8.encode(jsonEncode(json)));

  static String _b64(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');
}
