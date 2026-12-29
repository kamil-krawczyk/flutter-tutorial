// Plik: packages/taskboard_server/lib/src/auth/oidc_setup.dart
import 'dart:io';

import 'package:http/io_client.dart';

import '../config.dart';
import 'oidc.dart';

/// Weryfikator OIDC z konfiguracji albo `null`, gdy OIDC jest wyłączone.
OidcVerifier? oidcVerifierFor(ServerConfig config) {
  final issuer = config.oidcIssuer;
  if (issuer == null) return null;
  final context = SecurityContext(withTrustedRoots: true);
  if (config.oidcCa case final ca?) {
    context.setTrustedCertificates(ca); // lokalne CA dostawcy (moduł 4.1)
  }
  return OidcVerifier(
    issuer: issuer,
    audience: config.oidcClientId,
    client: IOClient(HttpClient(context: context)),
  );
}
