// Plik: packages/taskboard_server/tool/multicore.dart
import 'dart:io';
import 'dart:isolate';

import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:taskboard_server/taskboard_server.dart';

/// EKSPERYMENT (moduł 8.2), nie do produkcji: N isolate'ów obsługuje ten
/// sam port (`shared: true`), każdy z własnym połączeniem z bazą
/// i WŁASNYM stanem w pamięci (kanał na żywo, limity, sesje WebSocket).
///
///   ISOLATES=4 dart run tool/multicore.dart
Future<void> main() async {
  final environment = Platform.environment;
  final config = ServerConfig.fromEnvironment(environment);
  final count = int.parse(environment['ISOLATES'] ?? '4');
  // Migracje raz, przed startem isolate'ów: równoległe wykonanie tych samych
  // kroków przez kilka połączeń skończyłoby się błędem.
  final setup = openDatabase(config.databasePath);
  migrate(setup);
  setup.close();
  for (var i = 1; i < count; i++) {
    // Do isolate'u wysyłamy mapę zmiennych, a nie ServerConfig: obiekty
    // z zasobami systemu (InternetAddress) nie zawsze da się przesłać.
    await Isolate.spawn(_serve, environment, debugName: 'serwer-$i');
  }
  await _serve(environment); // główny isolate też obsługuje żądania
  print("$count isolate'ów na porcie ${config.port} (Ctrl+C kończy)");
}

Future<void> _serve(Map<String, String> environment) async {
  final config = ServerConfig.fromEnvironment(environment);
  final db = openDatabase(config.databasePath); // osobne połączenie
  final sessions = SessionService(
    db,
    JwtSigner(
      loadOrCreateSecret(config.tokenSecret, '${config.dataDir}/token.secret'),
    ),
  );
  final repository = SqliteRepository(db);
  final handler = buildHandler(
    repository: repository,
    attachments: AttachmentStore(config.dataDir),
    accounts: AccountService(
      db,
      hasher: PasswordHasher(),
      mailer: FileMailer('${config.dataDir}/outbox'),
      publicUrl: config.publicUrl,
    ),
    sessions: sessions,
    live: LiveHub(repository, sessions, EventLog(db)),
    rateLimiter: null, // limit w pamięci byłby osobny w każdym izolacie
    idempotencyDb: db,
    devices: DeviceStore(db),
    notifications: NotificationOutbox(db),
    logger: Logger.silent(),
  );
  // `shared: true`: kilka isolate'ów może nasłuchiwać na tym samym porcie,
  // a system rozdziela między nie przychodzące połączenia.
  await shelf_io.serve(handler, config.host, config.port, shared: true);
}
