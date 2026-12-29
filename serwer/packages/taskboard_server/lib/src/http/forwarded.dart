// Plik: packages/taskboard_server/lib/src/http/forwarded.dart
import 'dart:io';

import 'package:shelf/shelf.dart';

const _clientKey = 'taskboard.client_address';

/// Adres klienta za odwrotnym proxy (moduł 8.3).
///
/// Za proxy (Caddy, nginx, równoważnik w chmurze) połączenie przychodzi
/// od proxy, a prawdziwy adres klienta jest w nagłówku
/// `X-Forwarded-For: klient, proxy1, proxy2`. Nagłówek może jednak wysłać
/// każdy, więc wierzymy mu tylko wtedy, gdy połączenie przyszło od
/// zaufanego proxy z [trustedProxies]. Idziemy od prawej i bierzemy
/// pierwszy adres, który nie jest naszym proxy: to adres dopisany przez
/// nasze proxy, a wszystko na lewo od niego mógł wpisać klient.
Middleware forwardedFor(Set<String> trustedProxies) {
  return (Handler inner) {
    return (Request request) {
      final peer = _peer(request);
      final header = request.headers['x-forwarded-for'];
      if (header == null || peer == null || !trustedProxies.contains(peer)) {
        return inner(request);
      }
      final chain = [
        for (final part in header.split(','))
          if (part.trim().isNotEmpty) part.trim(),
      ];
      final client = chain.reversed.firstWhere(
        (address) => !trustedProxies.contains(address),
        orElse: () => peer,
      );
      return inner(request.change(context: {_clientKey: client}));
    };
  };
}

String? _peer(Request request) =>
    (request.context['shelf.io.connection_info'] as HttpConnectionInfo?)
        ?.remoteAddress
        .address;

extension ClientAddress on Request {
  /// Adres IP klienta: z [forwardedFor], gdy żądanie przyszło przez
  /// zaufane proxy, a w przeciwnym razie adres połączenia.
  String get clientAddress =>
      context[_clientKey] as String? ?? _peer(this) ?? 'nieznany';
}
