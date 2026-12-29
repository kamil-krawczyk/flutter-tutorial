// Plik: packages/taskboard_idp/bin/idp.dart
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:taskboard_idp/taskboard_idp.dart';

/// Uruchomienie: TLS_CERT=certs/server.crt TLS_KEY=certs/server.key
///   dart run taskboard_idp:idp
Future<void> main() async {
  final env = Platform.environment;
  final port = int.parse(env['PORT'] ?? '9443');
  final issuer = Uri.parse(env['ISSUER'] ?? 'https://localhost:$port');
  final context = SecurityContext()
    ..useCertificateChain(env['TLS_CERT'] ?? 'certs/server.crt')
    ..usePrivateKey(env['TLS_KEY'] ?? 'certs/server.key');

  final provider = DevIdentityProvider(issuer);
  final server = await shelf_io.serve(
    const Pipeline().addMiddleware(logRequests()).addHandler(provider.handler),
    InternetAddress.loopbackIPv4,
    port,
    securityContext: context,
  );
  print('Dostawca tożsamości: $issuer (port ${server.port})');
}
