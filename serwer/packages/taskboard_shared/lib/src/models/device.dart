// Plik: packages/taskboard_shared/lib/src/models/device.dart
import 'json.dart';

/// Rodzaj kanału powiadomień. W produkcji doszłyby `fcm` (Android,
/// web) i `apns` (iOS, macOS) z tokenem urządzenia jako adresem.
enum DeviceKind {
  /// Żądanie HTTP POST pod wskazany adres, podpisane HMAC.
  webhook,

  /// Plik na serwerze (do ćwiczeń i testów); adres jest pomijany.
  file,
}

/// Urządzenie zarejestrowane do powiadomień.
final class Device {
  final int id;
  final DeviceKind kind;
  final String address;
  final DateTime createdAt;

  const Device({
    required this.id,
    required this.kind,
    required this.address,
    required this.createdAt,
  });

  factory Device.fromJson(Map<String, Object?> json) => switch (json) {
    {
      'id': int id,
      'kind': String kind,
      'address': String address,
      'createdAt': Object createdAt,
    } =>
      Device(
        id: id,
        kind: DeviceKind.values.byName(kind),
        address: address,
        createdAt: dateFromJson(createdAt),
      ),
    _ => throw FormatException('Niepoprawne urządzenie', json),
  };

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'address': address,
    'createdAt': dateToJson(createdAt),
  };
}

/// Prośba o rejestrację urządzenia.
final class NewDevice {
  final DeviceKind kind;
  final String address;

  const NewDevice({required this.kind, this.address = ''});

  factory NewDevice.fromJson(Map<String, Object?> json) => switch (json) {
    {'kind': String kind} when DeviceKind.values.asNameMap()[kind] != null =>
      NewDevice(
        kind: DeviceKind.values.byName(kind),
        address: json['address'] as String? ?? '',
      ),
    _ => throw FormatException('Oczekiwano {"kind": "webhook|file"}', json),
  };

  Map<String, Object?> toJson() => {'kind': kind.name, 'address': address};
}

/// Odpowiedź na rejestrację: urządzenie i sekret do weryfikacji podpisów.
/// Sekret serwer pokazuje tylko raz, przy rejestracji.
final class DeviceRegistration {
  final Device device;
  final String secret;

  const DeviceRegistration(this.device, this.secret);

  factory DeviceRegistration.fromJson(Map<String, Object?> json) =>
      switch (json) {
        {'device': Map<String, Object?> device, 'secret': String secret} =>
          DeviceRegistration(Device.fromJson(device), secret),
        _ => throw FormatException('Niepoprawna rejestracja', json),
      };

  Map<String, Object?> toJson() => {
    'device': device.toJson(),
    'secret': secret,
  };
}
