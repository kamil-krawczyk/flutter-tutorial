// Plik: packages/taskboard_server/test/config_test.dart
import 'dart:io';

import 'package:taskboard_server/taskboard_server.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

void main() {
  test('domyślnie localhost:8080', () {
    final config = ServerConfig.fromEnvironment({});
    expect(config.host, InternetAddress.loopbackIPv4);
    expect(config.port, 8080);
  });

  test('HOST i PORT ze zmiennych środowiskowych', () {
    final config = ServerConfig.fromEnvironment({
      'HOST': '0.0.0.0',
      'PORT': '9000',
    });
    expect(config.host, InternetAddress.anyIPv4);
    expect(config.port, 9000);
  });

  test('błędny PORT to FormatException', () {
    expect(
      () => ServerConfig.fromEnvironment({'PORT': '99999'}),
      throwsFormatException,
    );
  });

  test('baza domyślnie w DATA_DIR', () {
    expect(ServerConfig.fromEnvironment({}).databasePath, 'data/taskboard.db');
    expect(
      ServerConfig.fromEnvironment({'DATA_DIR': '/srv/tb'}).databasePath,
      '/srv/tb/taskboard.db',
    );
    expect(
      ServerConfig.fromEnvironment({'DATABASE': ':memory:'}).databasePath,
      ':memory:',
    );
  });

  test('MIN_APP_VERSION i WEBHOOKS_ALLOW_LOCALHOST', () {
    final config = ServerConfig.fromEnvironment({
      'MIN_APP_VERSION': '1.2.0',
      'WEBHOOKS_ALLOW_LOCALHOST': 'true',
    });
    expect(config.minAppVersion, const AppVersion(1, 2, 0));
    expect(config.allowLocalhostWebhooks, isTrue);
    expect(ServerConfig.fromEnvironment({}).allowLocalhostWebhooks, isFalse);
    for (final bad in [
      {'MIN_APP_VERSION': 'najnowsza'},
      {'WEBHOOKS_ALLOW_LOCALHOST': 'tak'},
    ]) {
      expect(
        () => ServerConfig.fromEnvironment(bad),
        throwsFormatException,
        reason: '$bad',
      );
    }
  });
}
