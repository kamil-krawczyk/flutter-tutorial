import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulpit/m1_2/menu.dart';

const katalogIkony = 'macos/Runner/Assets.xcassets/AppIcon.appiconset';

/// Szerokość i wysokość obrazu PNG, zapisane w nagłówku IHDR
/// (bajty 16–23 pliku, liczby big-endian).
(int, int) rozmiarPng(File plik) {
  final dane = ByteData.sublistView(plik.readAsBytesSync());
  return (dane.getUint32(16), dane.getUint32(20));
}

void main() {
  test('wersja wkompilowana w aplikację to version z pubspec.yaml', () {
    final linia = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version: '));

    expect('$appBuildName+$appBuildNumber', linia.substring(9));
    expect(wersjaAplikacji(), '$appBuildName ($appBuildNumber)');
  });

  test('każdy obraz ikony ma rozmiar size × scale z Contents.json', () {
    final opis = jsonDecode(
      File('$katalogIkony/Contents.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final obrazy = (opis['images']! as List).cast<Map<String, Object?>>();

    expect(obrazy, hasLength(10));
    for (final obraz in obrazy) {
      final punkty = int.parse((obraz['size']! as String).split('x').first);
      final skala = int.parse((obraz['scale']! as String).replaceAll('x', ''));
      final plik = File('$katalogIkony/${obraz['filename']}');
      final bok = punkty * skala;

      expect(rozmiarPng(plik), (bok, bok), reason: '$obraz');
    }
  });
}
