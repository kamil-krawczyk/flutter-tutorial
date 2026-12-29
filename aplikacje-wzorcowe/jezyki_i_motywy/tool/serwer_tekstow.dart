import 'dart:io';

import 'package:jezyki_i_motywy/m1_8/serwer_tekstow.dart';

/// Serwer paczek tekstów dla przykładu z modułu 1.8. Uruchom z katalogu
/// projektu: dart run tool/serwer_tekstow.dart [port]
Future<void> main(List<String> argumenty) async {
  final port = argumenty.isEmpty ? 8801 : int.parse(argumenty.first);
  final serwer = await uruchomSerwerTekstow(
    Directory('serwer_tekstow'),
    port: port,
    dziennik: stdout.writeln,
  );
  stdout.writeln('Paczki tekstów: http://localhost:${serwer.port}/teksty/v1/');
}
