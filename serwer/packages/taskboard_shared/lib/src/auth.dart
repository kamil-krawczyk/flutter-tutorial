// Plik: packages/taskboard_shared/lib/src/auth.dart
import 'models/json.dart';
import 'validation.dart';

const minPasswordLength = 10;
const maxPasswordLength = 128;

/// Adres e-mail w postaci, w której go porównujemy i zapisujemy.
String normalizeEmail(String email) => email.trim().toLowerCase();

final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

FieldError? validateEmail(String email) {
  final normalized = normalizeEmail(email);
  if (normalized.length > 254 || !_email.hasMatch(normalized)) {
    return const FieldError('email', 'niepoprawny adres e-mail');
  }
  return null;
}

/// Reguły hasła według aktualnych zaleceń (NIST SP 800-63B): liczy się
/// długość, a nie wymuszone „znaki specjalne”. Spacje są dozwolone.
FieldError? validatePassword(String password) {
  final length = password.runes.length;
  if (length < minPasswordLength) {
    return const FieldError(
      'password',
      'musi mieć co najmniej $minPasswordLength znaków',
    );
  }
  if (length > maxPasswordLength) {
    return const FieldError(
      'password',
      'może mieć najwyżej $maxPasswordLength znaków',
    );
  }
  return null;
}

/// Dane logowania i rejestracji.
final class Credentials {
  final String email;
  final String password;

  const Credentials({required this.email, required this.password});

  factory Credentials.fromJson(Map<String, Object?> json) => switch (json) {
    {'email': String email, 'password': String password} => Credentials(
      email: email,
      password: password,
    ),
    _ => throw FormatException('Oczekiwano {"email", "password"}', json),
  };

  Map<String, Object?> toJson() => {'email': email, 'password': password};

  List<FieldError> validate() => [
    ?validateEmail(email),
    ?validatePassword(password),
  ];
}

/// Prośba o reset hasła.
final class PasswordResetRequest {
  final String email;

  const PasswordResetRequest(this.email);

  factory PasswordResetRequest.fromJson(Map<String, Object?> json) =>
      switch (json) {
        {'email': String email} => PasswordResetRequest(email),
        _ => throw FormatException('Oczekiwano {"email"}', json),
      };

  Map<String, Object?> toJson() => {'email': email};
}

/// Jednorazowy token z e-maila, opcjonalnie z nowym hasłem.
final class TokenConfirmation {
  final String token;
  final String? password;

  const TokenConfirmation(this.token, {this.password});

  factory TokenConfirmation.fromJson(Map<String, Object?> json) =>
      switch (json) {
        {'token': String token} => TokenConfirmation(
          token,
          password: switch (json['password']) {
            null => null,
            String password => password,
            final other => throw FormatException('password: napis', other),
          },
        ),
        _ => throw FormatException('Oczekiwano {"token"}', json),
      };

  Map<String, Object?> toJson() => {'token': token, 'password': ?password};
}

const maxDeviceNameLength = 100;

FieldError? validateDevice(String device) =>
    device.runes.length > maxDeviceNameLength
    ? const FieldError(
        'device',
        'może mieć najwyżej $maxDeviceNameLength znaków',
      )
    : null;

/// Logowanie z nazwą urządzenia (widoczną na liście sesji).
final class LoginRequest {
  final Credentials credentials;
  final String device;

  const LoginRequest(this.credentials, {this.device = 'nieznane urządzenie'});

  factory LoginRequest.fromJson(Map<String, Object?> json) => LoginRequest(
    Credentials.fromJson(json),
    device: switch (json['device']) {
      null => 'nieznane urządzenie',
      String device => device.trim(),
      final other => throw FormatException('device: napis', other),
    },
  );

  Map<String, Object?> toJson() => {...credentials.toJson(), 'device': device};

  /// Minimalnej długości hasła tu nie sprawdzamy: konto mogło powstać przy
  /// innych regułach. Górny limit chroni serwer przed haszowaniem megabajtów.
  List<FieldError> validate() => [
    ?validateEmail(credentials.email),
    if (credentials.password.runes.length > maxPasswordLength)
      ?validatePassword(credentials.password),
    ?validateDevice(device),
  ];
}

/// Para tokenów po zalogowaniu albo odświeżeniu.
final class TokenPair {
  final String accessToken;
  final String refreshToken;

  /// Ważność tokenu dostępu w sekundach.
  final int expiresIn;

  const TokenPair({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
  });

  factory TokenPair.fromJson(Map<String, Object?> json) => switch (json) {
    {
      'accessToken': String accessToken,
      'refreshToken': String refreshToken,
      'expiresIn': int expiresIn,
    } =>
      TokenPair(
        accessToken: accessToken,
        refreshToken: refreshToken,
        expiresIn: expiresIn,
      ),
    _ => throw FormatException('Niepoprawna para tokenów', json),
  };

  Map<String, Object?> toJson() => {
    'tokenType': 'Bearer',
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'expiresIn': expiresIn,
  };
}

final class RefreshRequest {
  final String refreshToken;

  const RefreshRequest(this.refreshToken);

  factory RefreshRequest.fromJson(Map<String, Object?> json) => switch (json) {
    {'refreshToken': String token} => RefreshRequest(token),
    _ => throw FormatException('Oczekiwano {"refreshToken"}', json),
  };

  Map<String, Object?> toJson() => {'refreshToken': refreshToken};
}

/// Zalogowane urządzenie na liście sesji.
final class SessionInfo {
  final int id;
  final String device;
  final DateTime createdAt;
  final DateTime lastUsedAt;
  final bool current;

  const SessionInfo({
    required this.id,
    required this.device,
    required this.createdAt,
    required this.lastUsedAt,
    required this.current,
  });

  factory SessionInfo.fromJson(Map<String, Object?> json) => switch (json) {
    {
      'id': int id,
      'device': String device,
      'createdAt': Object createdAt,
      'lastUsedAt': Object lastUsedAt,
      'current': bool current,
    } =>
      SessionInfo(
        id: id,
        device: device,
        createdAt: dateFromJson(createdAt),
        lastUsedAt: dateFromJson(lastUsedAt),
        current: current,
      ),
    _ => throw FormatException('Niepoprawna sesja', json),
  };

  Map<String, Object?> toJson() => {
    'id': id,
    'device': device,
    'createdAt': dateToJson(createdAt),
    'lastUsedAt': dateToJson(lastUsedAt),
    'current': current,
  };
}

/// Logowanie ID tokenem od zewnętrznego dostawcy tożsamości.
final class OidcLoginRequest {
  final String idToken;
  final String device;

  const OidcLoginRequest(this.idToken, {this.device = 'nieznane urządzenie'});

  factory OidcLoginRequest.fromJson(Map<String, Object?> json) =>
      switch (json) {
        {'idToken': String idToken} => OidcLoginRequest(
          idToken,
          device:
              optionalField<String>(json, 'device')?.trim() ??
              'nieznane urządzenie',
        ),
        _ => throw FormatException('Oczekiwano {"idToken"}', json),
      };

  Map<String, Object?> toJson() => {'idToken': idToken, 'device': device};
}
