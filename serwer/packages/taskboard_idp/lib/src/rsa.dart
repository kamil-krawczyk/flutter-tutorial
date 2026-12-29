// Plik: packages/taskboard_idp/lib/src/rsa.dart
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// Identyfikator DigestInfo dla SHA-256 w podpisie RSASSA-PKCS1-v1_5 (RS256).
const _sha256Id = '0609608648016503040201';

/// Nowa para kluczy RSA 2048 bitów.
AsymmetricKeyPair<RSAPublicKey, RSAPrivateKey> generateRsaKeyPair() {
  final seed = Random.secure();
  final random = FortunaRandom()
    ..seed(
      KeyParameter(
        Uint8List.fromList(List.generate(32, (_) => seed.nextInt(256))),
      ),
    );
  final generator = RSAKeyGenerator()
    ..init(
      ParametersWithRandom(
        RSAKeyGeneratorParameters(BigInt.from(65537), 2048, 64),
        random,
      ),
    );
  return generator.generateKeyPair();
}

List<int> rs256Sign(RSAPrivateKey key, List<int> data) {
  final signer = RSASigner(SHA256Digest(), _sha256Id)
    ..init(true, PrivateKeyParameter<RSAPrivateKey>(key));
  return signer.generateSignature(Uint8List.fromList(data)).bytes;
}

bool rs256Verify(RSAPublicKey key, List<int> data, List<int> signature) {
  final verifier = RSASigner(SHA256Digest(), _sha256Id)
    ..init(false, PublicKeyParameter<RSAPublicKey>(key));
  try {
    return verifier.verifySignature(
      Uint8List.fromList(data),
      RSASignature(Uint8List.fromList(signature)),
    );
  } on ArgumentError {
    return false; // podpis o złej długości
  }
}

/// Klucz publiczny jako JWK (RFC 7517): `n` i `e` w Base64url.
Map<String, Object?> publicKeyToJwk(RSAPublicKey key, String kid) => {
  'kty': 'RSA',
  'use': 'sig',
  'alg': 'RS256',
  'kid': kid,
  'n': _b64(_bytes(key.modulus!)),
  'e': _b64(_bytes(key.publicExponent!)),
};

RSAPublicKey? publicKeyFromJwk(Map<String, Object?> jwk) {
  if (jwk case {'kty': 'RSA', 'n': String n, 'e': String e}) {
    return RSAPublicKey(_int(n), _int(e));
  }
  return null;
}

String _b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

List<int> _bytes(BigInt value) {
  final hex = value.toRadixString(16);
  final padded = hex.length.isOdd ? '0$hex' : hex;
  return [
    for (var i = 0; i < padded.length; i += 2)
      int.parse(padded.substring(i, i + 2), radix: 16),
  ];
}

BigInt _int(String b64) {
  final bytes = base64Url.decode(base64Url.normalize(b64));
  return bytes.fold(BigInt.zero, (acc, byte) => (acc << 8) | BigInt.from(byte));
}
