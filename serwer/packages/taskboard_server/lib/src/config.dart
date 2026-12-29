// Plik: packages/taskboard_server/lib/src/config.dart
import 'dart:io';

import 'package:taskboard_shared/taskboard_shared.dart';

import 'observability/logger.dart';

/// Konfiguracja serwera odczytana ze zmiennych środowiskowych.
class ServerConfig {
  final InternetAddress host;
  final int port;

  /// Katalog z plikami statycznymi serwowanymi pod `/` albo `null`.
  final String? publicDir;

  /// Katalog na dane serwera: załączniki, a od sekcji 3 baza danych.
  final String dataDir;

  /// Największa dopuszczalna treść żądania w bajtach.
  final int maxBodyBytes;

  /// Plik bazy SQLite; `:memory:` daje bazę w pamięci.
  final String databasePath;

  /// Certyfikat (łańcuch PEM) i klucz prywatny serwera. Gdy oba są
  /// ustawione, serwer działa po HTTPS.
  final String? tlsCert;
  final String? tlsKey;

  /// Port, na którym serwer po HTTP przekierowuje na HTTPS (opcjonalny).
  final int? httpRedirectPort;

  /// Publiczny adres aplikacji do linków w e-mailach.
  final String publicUrl;

  /// Sekret do podpisywania tokenów ze zmiennej `TOKEN_SECRET`; bez niej
  /// serwer tworzy go w pliku `<DATA_DIR>/token.secret`.
  final String? tokenSecret;

  /// Dostawca tożsamości OIDC (opcjonalny): wystawca, identyfikator naszej
  /// aplikacji u dostawcy i ewentualny certyfikat CA dostawcy (moduł 4.1).
  final Uri? oidcIssuer;
  final String oidcClientId;
  final String? oidcCa;

  /// Originy aplikacji webowych, które mogą wołać API z przeglądarki.
  final Set<String> corsOrigins;

  /// Limit żądań na minutę z jednego adresu IP (0 = bez limitu).
  final int rateLimitPerMinute;

  /// Najstarsza obsługiwana wersja aplikacji (`null`: każda).
  final AppVersion? minAppVersion;

  /// Czy webhooki mogą wskazywać `localhost` (tylko do ćwiczeń).
  final bool allowLocalhostWebhooks;

  /// Logi w JSON (dla maszyn) zamiast tekstu (dla ludzi) i najniższy
  /// wypisywany poziom (moduł 8.1).
  final bool logJson;
  final Level logLevel;

  /// Adresy odwrotnych proxy, którym wierzymy w `X-Forwarded-For`.
  final Set<String> trustedProxies;

  /// Katalog kopii zapasowych bazy (`null`: bez kopii) i ile ich trzymać.
  final String? backupDir;
  final int backupKeep;

  bool get tls => tlsCert != null;

  const ServerConfig({
    required this.host,
    required this.port,
    this.publicDir,
    this.dataDir = 'data',
    this.maxBodyBytes = 10 * 1024 * 1024,
    String? databasePath,
    this.tlsCert,
    this.tlsKey,
    this.httpRedirectPort,
    String? publicUrl,
    this.tokenSecret,
    this.oidcIssuer,
    this.oidcClientId = 'taskboard',
    this.oidcCa,
    this.corsOrigins = const {},
    this.rateLimitPerMinute = 300,
    this.minAppVersion,
    this.allowLocalhostWebhooks = false,
    this.logJson = false,
    this.logLevel = Level.info,
    this.trustedProxies = const {},
    this.backupDir,
    this.backupKeep = 7,
  }) : databasePath = databasePath ?? '$dataDir/taskboard.db',
       publicUrl =
           publicUrl ??
           '${tlsCert == null ? 'http' : 'https'}://localhost:$port';

  /// Czyta `HOST`, `PORT`, `PUBLIC_DIR`, `DATA_DIR`, `MAX_BODY_BYTES`,
  /// `DATABASE`, `TLS_CERT`, `TLS_KEY`, `HTTP_REDIRECT_PORT`, `PUBLIC_URL`
  /// `TOKEN_SECRET`, `OIDC_ISSUER`, `OIDC_CLIENT_ID`, `OIDC_CA`,
  /// `CORS_ORIGINS` (lista po przecinkach), `RATE_LIMIT` (na minutę)
  /// `MIN_APP_VERSION`, `WEBHOOKS_ALLOW_LOCALHOST` (`true`/`false`),
  /// `LOG_FORMAT` (`text`/`json`), `LOG_LEVEL` (`debug`…`error`),
  /// `TRUSTED_PROXIES` (adresy IP po przecinkach), `BACKUP_DIR`
  /// i `BACKUP_KEEP`.
  /// Przyjmuje mapę zamiast sięgać do `Platform.environment`, żeby dało się
  /// ją przetestować.
  factory ServerConfig.fromEnvironment(Map<String, String> env) {
    String? text(String name) => switch (env[name]) {
      null || '' => null,
      final value => value,
    };
    int? number(String name, int min, int max) => switch (text(name)) {
      null => null,
      final value => switch (int.tryParse(value)) {
        final n? when n >= min && n <= max => n,
        _ => throw FormatException('$name musi być liczbą $min–$max', value),
      },
    };

    final (tlsCert, tlsKey) = (text('TLS_CERT'), text('TLS_KEY'));
    if ((tlsCert == null) != (tlsKey == null)) {
      throw FormatException(
        'TLS_CERT i TLS_KEY trzeba podać razem',
        tlsCert ?? tlsKey,
      );
    }
    final tokenSecret = text('TOKEN_SECRET');
    if (tokenSecret != null && tokenSecret.length < 32) {
      throw const FormatException(
        'TOKEN_SECRET musi mieć co najmniej 32 znaki',
        '(ukryto)',
      );
    }
    final redirect = number('HTTP_REDIRECT_PORT', 1, 65535);
    if (redirect != null && tlsCert == null) {
      throw FormatException('HTTP_REDIRECT_PORT wymaga TLS', '$redirect');
    }

    return ServerConfig(
      host: switch (text('HOST')) {
        null => InternetAddress.loopbackIPv4,
        final value =>
          InternetAddress.tryParse(value) ??
              (throw FormatException('HOST musi być adresem IP', value)),
      },
      port: number('PORT', 0, 65535) ?? defaultPort,
      publicDir: text('PUBLIC_DIR'),
      dataDir: text('DATA_DIR') ?? 'data',
      maxBodyBytes: number('MAX_BODY_BYTES', 1024, 1 << 30) ?? 10 * 1024 * 1024,
      databasePath: text('DATABASE'),
      tlsCert: tlsCert,
      tlsKey: tlsKey,
      httpRedirectPort: redirect,
      publicUrl: text('PUBLIC_URL'),
      tokenSecret: tokenSecret,
      oidcIssuer: switch (text('OIDC_ISSUER')) {
        null => null,
        final value =>
          Uri.tryParse(value) ??
              (throw FormatException('OIDC_ISSUER musi być adresem', value)),
      },
      oidcClientId: text('OIDC_CLIENT_ID') ?? 'taskboard',
      oidcCa: text('OIDC_CA'),
      corsOrigins: {
        for (final origin in (text('CORS_ORIGINS') ?? '').split(','))
          if (origin.trim().isNotEmpty) origin.trim(),
      },
      rateLimitPerMinute: number('RATE_LIMIT', 0, 1000000) ?? 300,
      minAppVersion: switch (text('MIN_APP_VERSION')) {
        null => null,
        final value => AppVersion.parse(value), // FormatException jak wyżej
      },
      allowLocalhostWebhooks: switch (text('WEBHOOKS_ALLOW_LOCALHOST')) {
        null || 'false' => false,
        'true' => true,
        final value => throw FormatException(
          'WEBHOOKS_ALLOW_LOCALHOST: true albo false',
          value,
        ),
      },
      logJson: switch (text('LOG_FORMAT')) {
        null || 'text' => false,
        'json' => true,
        final value => throw FormatException(
          'LOG_FORMAT: text albo json',
          value,
        ),
      },
      logLevel: switch (text('LOG_LEVEL')) {
        null => Level.info,
        final value =>
          Level.values.asNameMap()[value] ??
              (throw FormatException(
                'LOG_LEVEL: ${Level.values.map((l) => l.name).join(', ')}',
                value,
              )),
      },
      trustedProxies: {
        for (final address in (text('TRUSTED_PROXIES') ?? '').split(','))
          if (address.trim() case final a when a.isNotEmpty)
            InternetAddress.tryParse(a)?.address ??
                (throw FormatException('TRUSTED_PROXIES: adresy IP', a)),
      },
      backupDir: text('BACKUP_DIR'),
      backupKeep: number('BACKUP_KEEP', 1, 1000) ?? 7,
    );
  }
}
