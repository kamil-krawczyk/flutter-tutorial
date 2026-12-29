// Plik: packages/taskboard_server/lib/src/notify/devices.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

/// Urządzenia użytkowników do powiadomień.
class DeviceStore {
  final Database _db;
  final _random = Random.secure();

  DeviceStore(this._db);

  /// Rejestruje urządzenie i zwraca je z nowym sekretem do podpisów.
  DeviceRegistration register(int userId, NewDevice input) {
    final secret = base64Url
        .encode([for (var i = 0; i < 32; i++) _random.nextInt(256)])
        .replaceAll('=', '');
    final row = _db.select(
      'INSERT INTO devices (user_id, kind, address, secret, created_at) '
      'VALUES (?, ?, ?, ?, ?) RETURNING *',
      [
        userId,
        input.kind.name,
        input.address,
        secret,
        dateToJson(DateTime.now()),
      ],
    ).single;
    return DeviceRegistration(_device(row), secret);
  }

  List<Device> list(int userId) => [
    for (final row in _db.select(
      'SELECT * FROM devices WHERE user_id = ? ORDER BY id',
      [userId],
    ))
      _device(row),
  ];

  /// `false`, gdy użytkownik nie ma takiego urządzenia.
  bool remove(int userId, int id) {
    _db.execute('DELETE FROM devices WHERE id = ? AND user_id = ?', [
      id,
      userId,
    ]);
    return _db.updatedRows == 1;
  }

  static Device _device(Row row) => Device(
    id: row['id'] as int,
    kind: DeviceKind.values.byName(row['kind'] as String),
    address: row['address'] as String,
    createdAt: dateFromJson(row['created_at']),
  );
}

/// Sprawdza adres webhooka. Serwer wyśle pod niego żądania, więc bez
/// kontroli użytkownik mógłby kazać mu pukać do usług w sieci
/// wewnętrznej (SSRF): bazy, panelu administracyjnego, metadanych chmury.
///
/// [allowLocalhost] dopuszcza `http://localhost` (ćwiczenia na jednej
/// maszynie). Bez niego wymagany jest HTTPS i adres publiczny.
String? webhookUrlProblem(String address, {required bool allowLocalhost}) {
  final uri = Uri.tryParse(address);
  if (uri == null || !uri.hasAuthority || uri.host.isEmpty) {
    return 'Oczekiwano pełnego adresu, np. https://example.com/hook';
  }
  if (uri.scheme != 'http' && uri.scheme != 'https') {
    return 'Dozwolone są tylko http i https';
  }
  if (uri.userInfo.isNotEmpty) return 'Adres nie może zawierać hasła';
  // `localhost.` z kropką na końcu to ta sama nazwa.
  final host = uri.host.toLowerCase().replaceFirst(RegExp(r'\.+$'), '');
  final ip = InternetAddress.tryParse(host);
  final local =
      host == 'localhost' ||
      host.endsWith('.localhost') ||
      (ip != null && !isPublicAddress(ip));
  if (local) {
    final loopback = host == 'localhost' || (ip?.isLoopback ?? false);
    return allowLocalhost && loopback
        ? null
        : 'Adresy lokalne i prywatne są niedozwolone';
  }
  return uri.scheme == 'https' ? null : 'Wymagany jest HTTPS';
}

/// Czy [ip] leży w publicznym internecie. Wszystko, co nie jest wyraźnie
/// publiczne, odrzucamy: zakresy specjalne IPv4 (rejestr IANA), a z IPv6
/// przepuszczamy tylko `2000::/3` bez podzakresów specjalnych.
bool isPublicAddress(InternetAddress ip) {
  var bytes = ip.rawAddress;
  // Adres IPv4 zapisany w IPv6 (`::ffff:10.0.0.5`) oceniamy jak IPv4.
  if (bytes.length == 16 &&
      bytes.take(10).every((b) => b == 0) &&
      bytes[10] == 0xff &&
      bytes[11] == 0xff) {
    bytes = bytes.sublist(12);
  }
  return switch (bytes) {
    [0 || 10 || 127, _, _, _] => false, // „ta sieć”, prywatne, loopback
    [100, >= 64 && < 128, _, _] => false, // 100.64.0.0/10: sieć operatora
    [169, 254, _, _] => false, // link-local, metadane chmury
    [172, >= 16 && < 32, _, _] => false, // 172.16.0.0/12
    [192, 168, _, _] || [192, 0, 0 || 2, _] || [192, 88, 99, _] => false,
    [198, 18 || 19, _, _] || [198, 51, 100, _] => false, // testy, przykłady
    [203, 0, 113, _] => false, // przykłady w dokumentacji
    [>= 224, _, _, _] => false, // multicast, zarezerwowane, broadcast
    [_, _, _, _] => true,
    [0x20, 0x01, < 2, ...] => false, // 2001::/23: protokoły (np. Teredo)
    [0x20, 0x01, 0x0d, 0xb8, ...] => false, // przykłady w dokumentacji
    [0x20, 0x02, ...] => false, // 6to4: adres IPv4 w środku
    [0x3f, 0xff, < 16, ...] => false, // 3fff::/20: przykłady
    [final first, ...] => first & 0xe0 == 0x20, // 2000::/3
    _ => false,
  };
}
