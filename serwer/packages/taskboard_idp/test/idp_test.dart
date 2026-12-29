// Plik: packages/taskboard_idp/test/idp_test.dart
import 'dart:convert';

import 'package:taskboard_idp/src/rsa.dart';
import 'package:taskboard_idp/taskboard_idp.dart';
import 'package:test/test.dart';

void main() {
  test('ID token podpisany kluczem opublikowanym w JWKS', () {
    final idp = DevIdentityProvider(Uri.parse('https://idp.test'));
    final token = idp.issueIdToken(email: 'a@example.com', audience: 'app');
    final [header, claims, signature] = token.split('.');
    final kid = (jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(header))),
    ) as Map)['kid'];
    final jwk = ((idp.jwks()['keys'] as List).single as Map<String, Object?>);
    expect(jwk['kid'], kid);
    expect(
      rs256Verify(
        publicKeyFromJwk(jwk)!,
        utf8.encode('$header.$claims'),
        base64Url.decode(base64Url.normalize(signature)),
      ),
      isTrue,
    );
  });

  test('rotacja zostawia stary klucz w JWKS', () {
    final idp = DevIdentityProvider(Uri.parse('https://idp.test'))..rotateKey();
    expect(
      [for (final k in idp.jwks()['keys'] as List) (k as Map)['kid']],
      ['klucz-1', 'klucz-2'],
    );
  });
}
