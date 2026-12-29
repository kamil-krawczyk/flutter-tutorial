import 'dart:convert';
import 'dart:io';

import 'package:http/io_client.dart';
import 'package:web_socket_channel/io.dart';

import 'polaczenie.dart';

/// Desktop: zaufanie systemu plus, jeśli podano, lokalne CA serwera.
Polaczenie utworzPolaczenie(String zaufaneCa) {
  HttpClient klientHttp() {
    if (zaufaneCa.isEmpty) return HttpClient();
    final kontekst = SecurityContext(withTrustedRoots: true)
      ..setTrustedCertificatesBytes(utf8.encode(zaufaneCa));
    return HttpClient(context: kontekst);
  }

  return (
    klient: IOClient(klientHttp()),
    otworzKanal: (Uri adres) =>
        IOWebSocketChannel.connect(adres, customClient: klientHttp()),
  );
}
