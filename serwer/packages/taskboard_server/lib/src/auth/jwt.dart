// Plik: packages/taskboard_server/lib/src/auth/jwt.dart
import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Minimalny JWT podpisywany HMAC-SHA256 (HS256): `nagłówek.dane.podpis`,
/// każda część w Base64url. Podpisuje i weryfikuje TYLKO HS256.
class JwtSigner {
  final Hmac _hmac;

  JwtSigner(List<int> secret) : _hmac = Hmac(sha256, secret) {
    if (secret.length < 32) {
      throw ArgumentError('Sekret JWT musi mieć co najmniej 32 bajty');
    }
  }

  static const _header = {'alg': 'HS256', 'typ': 'JWT'};

  String sign(Map<String, Object?> claims) {
    final signingInput = '${_encode(_header)}.${_encode(claims)}';
    final signature = _hmac.convert(utf8.encode(signingInput)).bytes;
    return '$signingInput.${_b64(signature)}';
  }

  /// Dane z tokenu albo `null`, gdy token jest uszkodzony, ma zły podpis,
  /// inny algorytm niż HS256 albo minął jego termin (`exp`, w sekundach).
  Map<String, Object?>? verify(String token, {required DateTime now}) {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    try {
      // Algorytm z nagłówka NIE decyduje o sposobie weryfikacji: akceptujemy
      // tylko HS256. Token z "alg": "none" i pustym podpisem nie przejdzie.
      if (_decode(parts[0]) case {'alg': 'HS256'}) {
      } else {
        return null;
      }
      final expected = _hmac.convert(utf8.encode('${parts[0]}.${parts[1]}'));
      final actual = base64Url.decode(base64Url.normalize(parts[2]));
      if (!_constantTimeEquals(expected.bytes, actual)) return null;

      final claims = _decode(parts[1]);
      if (claims case {'exp': int exp}
          when exp > now.millisecondsSinceEpoch ~/ 1000) {
        return claims;
      }
      return null;
    } on FormatException {
      return null;
    }
  }

  static String _encode(Map<String, Object?> json) =>
      _b64(utf8.encode(jsonEncode(json)));

  static Map<String, Object?> _decode(String part) => switch (jsonDecode(
    utf8.decode(base64Url.decode(base64Url.normalize(part))),
  )) {
    final Map<String, Object?> map => map,
    _ => throw const FormatException('Oczekiwano obiektu JSON'),
  };

  static String _b64(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
