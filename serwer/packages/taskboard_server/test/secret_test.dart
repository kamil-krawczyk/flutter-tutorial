// Plik: packages/taskboard_server/test/secret_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:taskboard_server/taskboard_server.dart';
import 'package:test/test.dart';

void main() {
  late String path;

  setUp(() {
    final dir = Directory.systemTemp.createTempSync('taskboard_secret');
    addTearDown(() => dir.deleteSync(recursive: true));
    path = '${dir.path}/token.secret';
  });

  test('ze zmiennej środowiskowej; za krótki: błąd', () {
    final secret = 'x' * 32;
    expect(loadOrCreateSecret(secret, path), utf8.encode(secret));
    expect(() => loadOrCreateSecret('krótki', path), throwsFormatException);
    expect(File(path).existsSync(), isFalse); // plik niepotrzebny
  });

  test('bez zmiennej: plik tworzony raz i czytany przy kolejnym starcie', () {
    final first = loadOrCreateSecret(null, path);
    expect(first, hasLength(32));
    expect(loadOrCreateSecret(null, path), first); // „restart serwera”
  });

  test('plik z sekretem czyta tylko właściciel', () {
    loadOrCreateSecret(null, path);
    expect(File(path).statSync().modeString(), 'rw-------');
  }, testOn: '!windows');
}
