import 'dart:convert';

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'konfiguracja.g.dart';

/// Wersja wysyłana w nagłówku x-app-version: ta sama co `version`
/// w pubspec.yaml, bez numeru kompilacji.
const wersjaAplikacji = '0.1.0';

/// Z jakim serwerem rozmawia aplikacja. [zaufaneCa] to certyfikat
/// lokalnego CA (PEM) albo pusty napis, gdy wystarczy zaufanie systemu.
typedef Konfiguracja = ({
  Uri adresSerwera,
  String zaufaneCa,
  String wersjaAplikacji,
});

/// Wartości z --dart-define albo z pliku --dart-define-from-file=local.json
/// (te same nazwy co w aplikacji z modułu 9.2 backendu). Adres względny,
/// np. TASKBOARD_SERVER=/, odnosi się do adresu strony: aplikacja webowa
/// i API pod jednym originem, za serwerem z tool/serwer.dart (web 4.1).
@Riverpod(keepAlive: true)
Konfiguracja konfiguracja(Ref ref) {
  const adres = String.fromEnvironment(
    'TASKBOARD_SERVER',
    defaultValue: 'http://localhost:8080',
  );
  const caBase64 = String.fromEnvironment('TASKBOARD_CA');
  return (
    adresSerwera: Uri.base.resolve(adres),
    zaufaneCa: utf8.decode(base64.decode(caBase64)),
    wersjaAplikacji: wersjaAplikacji,
  );
}
