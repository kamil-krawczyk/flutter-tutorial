// Plik: packages/taskboard_server/bin/server.dart
import 'dart:async';
import 'dart:io';

import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:taskboard_server/src/data/migrations.dart' show migrations;
import 'package:taskboard_server/src/http/security_headers.dart';
import 'package:taskboard_server/src/live/live_handler.dart' show CloseCodes;
import 'package:taskboard_server/src/maintenance/maintenance.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

Future<void> main() async {
  final ServerConfig config;
  try {
    config = ServerConfig.fromEnvironment(Platform.environment);
  } on FormatException catch (e) {
    stderr.writeln('Błędna konfiguracja: ${e.message} (podano: ${e.source})');
    exitCode = 78; // EX_CONFIG
    return;
  }
  if (config.publicDir case final dir? when !Directory(dir).existsSync()) {
    stderr.writeln(
      'Błędna konfiguracja: PUBLIC_DIR nie istnieje (podano: $dir)',
    );
    exitCode = 78;
    return;
  }

  SecurityContext loadTls() => SecurityContext()
    ..useCertificateChain(config.tlsCert!)
    ..usePrivateKey(config.tlsKey!);
  SecurityContext? tls;
  if (config.tls) {
    try {
      tls = loadTls();
    } on Exception catch (e) {
      stderr.writeln('Błędna konfiguracja TLS: $e');
      exitCode = 78;
      return;
    }
  }

  final log = Logger(json: config.logJson, minimum: config.logLevel);
  Directory(config.dataDir).createSync(recursive: true);
  final db = openDatabase(config.databasePath);
  final events = EventLog(db);
  final maintenance = Maintenance(db, events);
  void backup(String reason) {
    if (config.backupDir case final dir?) {
      final path = maintenance.backup(dir, keep: config.backupKeep);
      log.info('backup', {'path': path, 'reason': reason});
    }
  }

  // Kopia PRZED migracjami: jeśli nowa wersja zepsuje schemat, jest do
  // czego wrócić (razem z poprzednią wersją programu).
  if (db.userVersion > 0 && db.userVersion < migrations.length) {
    backup('przed migracjami');
  }
  try {
    final applied = migrate(db);
    if (applied.isNotEmpty) log.info('migrations', {'applied': applied});
  } on StateError catch (e) {
    log.error('database', {'error': e.message});
    db.close();
    exitCode = 78;
    return;
  }

  final accounts = AccountService(
    db,
    hasher: PasswordHasher(),
    mailer: FileMailer('${config.dataDir}/outbox'),
    publicUrl: config.publicUrl,
  );
  final sessions = SessionService(
    db,
    JwtSigner(
      loadOrCreateSecret(config.tokenSecret, '${config.dataDir}/token.secret'),
    ),
  );
  final repository = SqliteRepository(db);
  final oidc = oidcVerifierFor(config);
  // Powiadomienia: kolejka w bazie i wysyłka w tle (moduł 6.4).
  final notifications = NotificationOutbox(db);
  final dispatcher = NotificationDispatcher(
    notifications,
    {
      DeviceKind.webhook: WebhookNotifier(
        webhookClient(allowLocalhost: config.allowLocalhostWebhooks),
      ),
      DeviceKind.file: FileNotifier('${config.dataDir}/notifications'),
    },
    onError: (e, stack) =>
        log.error('notifications', {'error': e, 'stack': stack}),
  )..start();
  final live = LiveHub(
    repository,
    sessions,
    events,
    minAppVersion: config.minAppVersion,
  );
  final readiness = Readiness(db);
  final handler = buildHandler(
    repository: repository,
    attachments: AttachmentStore(config.dataDir),
    accounts: accounts,
    sessions: sessions,
    live: live,
    oidc: oidc,
    corsOrigins: config.corsOrigins,
    rateLimiter: config.rateLimitPerMinute == 0
        ? null
        : TokenBuckets(
            capacity: config.rateLimitPerMinute,
            refillPerSecond: config.rateLimitPerMinute / 60,
          ),
    publicDir: config.publicDir,
    maxBodyBytes: config.maxBodyBytes,
    minAppVersion: config.minAppVersion,
    idempotencyDb: db,
    devices: DeviceStore(db),
    notifications: notifications,
    allowLocalhostWebhooks: config.allowLocalhostWebhooks,
    tls: config.tls,
    logger: log,
    audit: AuditLog(db),
    readiness: readiness,
    trustedProxies: config.trustedProxies,
  );
  var server = await shelf_io.serve(
    handler,
    config.host,
    config.port,
    securityContext: tls,
    poweredByHeader: null, // nie ogłaszamy, na czym działa serwer
    shared: true, // pozwala podmienić serwer przy wymianie certyfikatu
  );
  final scheme = tls == null ? 'http' : 'https';
  log.info('listening', {
    'url': '$scheme://${server.address.host}:${server.port}',
  });

  HttpServer? redirect;
  if (config.httpRedirectPort case final port?) {
    redirect = await shelf_io.serve(
      redirectToHttps(server.port),
      config.host,
      port,
    );
    log.info('redirecting', {'from': 'http://${server.address.host}:$port'});
  }

  // --- Nowy certyfikat bez restartu (moduł 8.3): `kill -HUP <pid>` ---
  // Certyfikat TLS jest wczytywany przy otwieraniu gniazda, więc nowy
  // wymaga nowego gniazda. Otwieramy drugie na tym samym porcie
  // (`shared: true`), a stare zamykamy: trwające połączenia kończą się na
  // starym certyfikacie, nowe dostają nowy, nikt nie widzi przerwy.
  if (config.tls && !Platform.isWindows) {
    ProcessSignal.sighup.watch().listen((_) async {
      try {
        final replacement = await shelf_io.serve(
          handler,
          config.host,
          server.port,
          securityContext: loadTls(),
          poweredByHeader: null,
          shared: true,
        );
        final old = server;
        server = replacement;
        await old.close();
        log.info('tls.reloaded');
      } on Exception catch (e) {
        // Zły plik certyfikatu: zostajemy przy starym, zamiast przestać działać.
        log.error('tls.reload_failed', {'error': e});
      }
    });
  }

  // --- Zadania w tle (moduł 8.3): co godzinę porządki i sprawdzenie,
  // czy ostatnia kopia nie ma już doby ---
  void inBackground(String name, void Function() task) {
    // Wyjątek z timera zakończyłby cały serwer: zapisujemy go w logu.
    try {
      task();
    } catch (e, stack) {
      log.error('$name.failed', {'error': e, 'stack': stack});
    }
  }

  final timers = [
    Timer.periodic(const Duration(hours: 1), (_) {
      inBackground(
        'maintenance',
        () => log.info('maintenance', maintenance.runOnce()),
      );
      inBackground('backup', () {
        if (config.backupDir case final dir? when maintenance.backupDue(dir)) {
          backup('codzienna');
        }
      });
    }),
  ];

  // --- Zamykanie (moduł 8.1): SIGTERM (systemd, Docker, kill) i Ctrl+C ---
  final signal = await Future.any([
    ProcessSignal.sigint.watch().first,
    // Windows nie obsługuje SIGTERM: watch() rzuca tam wyjątek.
    if (!Platform.isWindows) ProcessSignal.sigterm.watch().first,
  ]);
  log.info('shutdown', {'signal': signal.name});
  // 1. /ready odpowiada 503: równoważnik obciążenia przestaje nas wybierać.
  readiness.shuttingDown = true;
  for (final timer in timers) {
    timer.cancel();
  }
  // 2. Koniec przyjmowania połączeń; trwające żądania mogą się dokończyć.
  final closing = server.close();
  await redirect?.close(force: true);
  // 3. Kanały na żywo i strumienie SSE same się nie skończą: zamykamy je
  //    kodem 4503, a klienci połączą się z inną (albo nową) instancją.
  live.closeAll(CloseCodes.serverShutdown, 'Restart serwera');
  // 4. Kończymy powiadomienie, które jest właśnie wysyłane; reszta czeka
  //    w kolejce w bazie na następne uruchomienie.
  final sending = dispatcher.stop();
  // 5. Wspólny limit na trwające żądania i wysyłkę, krótszy niż 10 s, po
  //    których Docker i Podman zabijają proces.
  // Bez `onTimeout`: `close()` zwraca w praktyce Future<ServerSocket>,
  // a funkcja zwracająca Future<dynamic> nie przeszłaby kontroli typów
  // w czasie wykonania. try/catch nie ma tego problemu.
  try {
    await Future.wait([closing, sending]).timeout(const Duration(seconds: 8));
  } on TimeoutException {
    log.warning('shutdown.forced', {'after': '8 s'});
    await server.close(force: true);
  }
  // 6. Baza na końcu: wszystkie zapisy są już zakończone.
  db.close();
  log.info('stopped');
  // Nasłuchiwanie sygnałów trzyma proces przy życiu; wychodzimy jawnie.
  exit(0);
}
