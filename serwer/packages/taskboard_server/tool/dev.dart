// Plik: packages/taskboard_server/tool/dev.dart
import 'dart:io';

import 'package:hotreloader/hotreloader.dart';
import 'package:shelf/shelf.dart';

import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:taskboard_server/src/http/chaos.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

Future<void> main() async {
  final config = ServerConfig.fromEnvironment(Platform.environment);
  Directory(config.dataDir).createSync(recursive: true);
  // Baza i magazyn plików powstają raz: hot reload nie zamyka połączenia.
  final db = openDatabase(config.databasePath);
  migrate(db);
  final repository = SqliteRepository(db);
  final attachments = AttachmentStore(config.dataDir);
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
  final oidc = oidcVerifierFor(config);
  // Powiadomienia: kolejka w bazie i wysyłka w tle (moduł 6.4).
  final notifications = NotificationOutbox(db);
  NotificationDispatcher(notifications, {
    DeviceKind.webhook: WebhookNotifier(
      webhookClient(allowLocalhost: config.allowLocalhostWebhooks),
    ),
    DeviceKind.file: FileNotifier('${config.dataDir}/notifications'),
  }).start();
  final live = LiveHub(
    repository,
    sessions,
    EventLog(db),
    minAppVersion: config.minAppVersion,
  );
  final log = Logger(json: config.logJson, minimum: config.logLevel);
  final audit = AuditLog(db);
  final readiness = Readiness(db);
  Handler build() => buildHandler(
    repository: repository,
    attachments: attachments,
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
    logger: log,
    audit: audit,
    readiness: readiness,
    trustedProxies: config.trustedProxies,
  );

  var handler = build();
  await HotReloader.create(
    onAfterReload: (ctx) {
      handler = build(); // routing zbudowany od nowa, z nowym kodem
      print('Hot reload: ${ctx.result.name}');
    },
  );

  // Zawodna sieć do ćwiczeń (moduł 6.3), np. CHAOS=drop=0.3,delay=200.
  final unreliable = chaosFromEnvironment(Platform.environment['CHAOS']);
  if (unreliable != null) print('CHAOS: ${Platform.environment['CHAOS']}');

  final server = await shelf_io.serve(
    (Request request) => (unreliable?.call(handler) ?? handler)(request),
    config.host,
    config.port,
  );
  print('Serwer (dev) na http://${server.address.host}:${server.port}');
}
