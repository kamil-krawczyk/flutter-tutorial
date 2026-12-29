// Plik: packages/taskboard_server/lib/src/auth/oidc.dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:pointycastle/export.dart';

/// Tożsamość potwierdzona przez zewnętrznego dostawcę.
final class OidcIdentity {
  final String issuer;
  final String subject;
  final String email;
  final bool emailVerified;

  const OidcIdentity({
    required this.issuer,
    required this.subject,
    required this.email,
    required this.emailVerified,
  });
}

/// Weryfikuje ID tokeny (JWT RS256) jednego dostawcy OpenID Connect.
///
/// Klucze publiczne pobiera z JWKS wskazanego w dokumencie discovery
/// i trzyma w pamięci. Nieznany `kid` (dostawca wymienił klucz) powoduje
/// ponowne pobranie, ale nie częściej niż raz na [refetchInterval].
class OidcVerifier {
  final Uri issuer;
  final String audience;
  final http.Client _http;
  final DateTime Function() _now;
  final Duration clockSkew;
  final Duration refetchInterval;

  Map<String, RSAPublicKey> _keys = {};
  DateTime? _fetchedAt;

  /// Trwające pobieranie, wspólne dla równoczesnych weryfikacji.
  Future<void>? _fetching;

  OidcVerifier({
    required this.issuer,
    required this.audience,
    required http.Client client,
    DateTime Function()? now,
    this.clockSkew = const Duration(minutes: 1),
    this.refetchInterval = const Duration(minutes: 1),
  }) : _http = client,
       _now = now ?? (() => DateTime.now().toUtc());

  /// Tożsamość z poprawnego tokenu albo `null`.
  Future<OidcIdentity?> verify(String idToken) async {
    final parts = idToken.split('.');
    if (parts.length != 3) return null;
    try {
      final header = _decode(parts[0]);
      // Tylko RS256 i tylko klucze z JWKS. Token z "alg": "HS256" i kluczem
      // publicznym użytym jako sekret HMAC (atak „pomylenia algorytmów”)
      // nie ma tu jak przejść.
      if (header case {'alg': 'RS256', 'kid': String kid}) {
        final key = await _key(kid);
        if (key == null) return null;
        final signed = utf8.encode('${parts[0]}.${parts[1]}');
        final signature = base64Url.decode(base64Url.normalize(parts[2]));
        if (!_verifyRs256(key, signed, signature)) return null;
        return _identity(_decode(parts[1]));
      }
      return null;
    } on FormatException {
      return null;
    }
  }

  OidcIdentity? _identity(Map<String, Object?> claims) {
    final now = _now();
    DateTime time(int seconds) =>
        DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
    if (claims
        case {
          'iss': final String iss,
          'sub': final String sub,
          'aud': final Object aud,
          'exp': final int exp,
          'iat': final int iat,
          'email': final String email,
        }
        when iss == '$issuer' &&
            (aud == audience ||
                (aud is List &&
                    aud.isNotEmpty &&
                    aud.every((a) => a == audience))) &&
            time(exp).isAfter(now.subtract(clockSkew)) &&
            time(iat).isBefore(now.add(clockSkew))) {
      return OidcIdentity(
        issuer: iss,
        subject: sub,
        email: email,
        emailVerified: claims['email_verified'] == true,
      );
    }
    return null;
  }

  Future<RSAPublicKey?> _key(String kid) async {
    if (_keys[kid] case final key?) return key;
    if (_fetching == null) {
      final fetchedAt = _fetchedAt;
      if (fetchedAt != null && _now().difference(fetchedAt) < refetchInterval) {
        return null; // nieznany klucz, a dopiero co pobieraliśmy JWKS
      }
      _fetching = _fetchKeys().whenComplete(() => _fetching = null);
    }
    await _fetching;
    return _keys[kid];
  }

  Future<void> _fetchKeys() async {
    _fetchedAt = _now();
    final discovery = await _getJson(
      issuer.resolve('/.well-known/openid-configuration'),
    );
    if (discovery
        case {'issuer': final String iss, 'jwks_uri': final String uri}
        when iss == '$issuer') {
      final jwks = await _getJson(Uri.parse(uri));
      _keys = {
        if (jwks case {'keys': final List<Object?> keys})
          for (final jwk in keys)
            if (jwk case {
              'kty': 'RSA',
              'kid': final String kid,
              'n': final String n,
              'e': final String e,
            })
              kid: RSAPublicKey(_int(n), _int(e)),
      };
    }
  }

  Future<Map<String, Object?>> _getJson(Uri uri) async {
    final response = await _http.get(uri).timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) {
      throw FormatException('${response.statusCode} z $uri');
    }
    return jsonDecode(response.body) as Map<String, Object?>;
  }

  static bool _verifyRs256(RSAPublicKey key, List<int> data, List<int> sig) {
    final verifier = RSASigner(SHA256Digest(), '0609608648016503040201')
      ..init(false, PublicKeyParameter<RSAPublicKey>(key));
    try {
      return verifier.verifySignature(
        Uint8List.fromList(data),
        RSASignature(Uint8List.fromList(sig)),
      );
    } on ArgumentError {
      return false;
    }
  }

  static Map<String, Object?> _decode(String part) => switch (jsonDecode(
    utf8.decode(base64Url.decode(base64Url.normalize(part))),
  )) {
    final Map<String, Object?> map => map,
    _ => throw const FormatException('Oczekiwano obiektu JSON'),
  };

  static BigInt _int(String b64) => base64Url
      .decode(base64Url.normalize(b64))
      .fold(BigInt.zero, (acc, byte) => (acc << 8) | BigInt.from(byte));
}
