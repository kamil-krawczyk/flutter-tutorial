// Plik: packages/taskboard_server/lib/src/observability/health.dart
import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart';

import '../http/json.dart';

/// Gotowość serwera do przyjmowania ruchu (`/ready`).
///
/// `/health` (*liveness*) odpowiada „proces żyje”: gdy milczy, trzeba go
/// zrestartować. `/ready` (*readiness*) odpowiada „mogę obsługiwać
/// żądania”: baza odpowiada, a serwer się nie zamyka. Przy `503`
/// równoważnik obciążenia przestaje kierować ruch do tej instancji, ale
/// jej nie zabija.
class Readiness {
  final Database _db;
  var shuttingDown = false;

  Readiness(this._db);

  Response handler(Request request) {
    if (shuttingDown) {
      return jsonResponse({'status': 'shutting_down'}, statusCode: 503);
    }
    try {
      _db.select('SELECT 1');
      final pending = _db
          .select(
            'SELECT count(*) AS n FROM notification_outbox '
            'WHERE sent_at IS NULL AND failed_at IS NULL',
          )
          .single['n'];
      return jsonResponse({'status': 'ready', 'pendingNotifications': pending});
    } on SqliteException catch (e) {
      return jsonResponse({
        'status': 'database_error',
        'error': e.message,
      }, statusCode: 503);
    }
  }
}
