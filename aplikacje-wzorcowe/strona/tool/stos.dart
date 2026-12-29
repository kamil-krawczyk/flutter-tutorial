// Tłumaczy stos wywołań z buildu release (main.dart.js) na pliki i linie
// Darta, korzystając z mapy źródeł z flutter build web --source-maps.
// Użycie: dart run tool/stos.dart build/web/main.dart.js.map < stos.txt
// stos.txt to linie „at …” skopiowane z konsoli Chrome.
import 'dart:convert';
import 'dart:io';

import 'package:source_map_stack_trace/source_map_stack_trace.dart';
import 'package:source_maps/source_maps.dart';
import 'package:stack_trace/stack_trace.dart';

Future<void> main(List<String> argumenty) async {
  final plikMapy = File(argumenty.single);
  // Ścieżki plików w mapie są względne wobec katalogu, w którym dart2js ją
  // zapisał (.dart_tool/flutter_build/<skrót>/), a nie wobec build/web.
  final mapa = parse(
    plikMapy.readAsStringSync(),
    mapUrl: Directory.current.uri.resolve('.dart_tool/flutter_build/x/'),
  );
  final tekst = await stdin.transform(utf8.decoder).join();
  final ramki = [
    for (final linia in const LineSplitter().convert(tekst))
      if (linia.trim().startsWith('at ')) Frame.parseV8('    ${linia.trim()}'),
  ];
  final stos = mapStackTrace(
    mapa,
    Trace(ramki),
    minified: true,
    packageMap: katalogiPakietow(),
    sdkRoot: Uri.parse('org-dartlang-sdk:///dart-sdk'),
  );
  stdout.write(stos);
}

/// Katalog lib/ każdego pakietu według .dart_tool/package_config.json,
/// żeby ścieżki plików z mapy zamienić na adresy package:.
Map<String, Uri> katalogiPakietow() {
  final plik = File('.dart_tool/package_config.json').absolute;
  final konfiguracja = jsonDecode(plik.readAsStringSync()) as Map;
  return {
    for (final pakiet in konfiguracja['packages'] as List)
      pakiet['name'] as String: plik.uri
          .resolve(katalog(pakiet['rootUri'] as String))
          .resolve(pakiet['packageUri'] as String),
  };
}

/// Adres katalogu kończy się ukośnikiem, inaczej resolve zgubi ostatni człon.
String katalog(String adres) => adres.endsWith('/') ? adres : '$adres/';
