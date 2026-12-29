// Plik: packages/taskboard_server/lib/src/observability/audit.dart
import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../http/authentication.dart';
import '../http/json.dart';
import '../http/middleware.dart';
import '../http/routing.dart';

/// Log audytowy: zdarzenia ważne dla bezpieczeństwa (logowania, zmiany
/// uprawnień, usunięcia), trwale w bazie. W odróżnieniu od logów
/// technicznych jest częścią danych aplikacji: odpowiada na pytanie
/// „kto i kiedy dał Olkowi dostęp do projektu?” także po roku.
class AuditLog {
  final Database _db;
  final DateTime Function() _now;

  AuditLog(this._db, {DateTime Function()? now})
    : _now = now ?? (() => DateTime.now().toUtc());

  void record(
    String action, {
    int? userId,
    String? target,
    Map<String, Object?> details = const {},
    String? ip,
    String? requestId,
  }) => _db.execute(
    'INSERT INTO audit_log (at, user_id, action, target, details, ip, '
    'request_id) VALUES (?, ?, ?, ?, ?, ?, ?)',
    [
      dateToJson(_now()),
      userId,
      action,
      target,
      details.isEmpty ? null : jsonEncode(details),
      ip,
      requestId,
    ],
  );

  /// Najnowsze wpisy użytkownika (bez szczegółów technicznych).
  List<Map<String, Object?>> forUser(int userId, {int limit = 50}) => [
    for (final row in _db.select(
      'SELECT at, action, target, ip FROM audit_log WHERE user_id = ? '
      'ORDER BY id DESC LIMIT ?',
      [userId, limit],
    ))
      {
        'at': row['at'],
        'action': row['action'],
        'target': ?row['target'],
        'ip': ?row['ip'],
      },
  ];
}

const _auditKey = 'taskboard.audit';

/// Udostępnia [log] trasom przez `request.audit(...)`.
Middleware auditing(AuditLog log) =>
    (Handler inner) =>
        (Request request) => inner(request.change(context: {_auditKey: log}));

extension AuditAccess on Request {
  /// Zapisuje zdarzenie zalogowanego użytkownika, z adresem klienta
  /// i numerem żądania. Bez middleware [auditing] nic nie robi.
  void audit(
    String action, {
    String? target,
    Map<String, Object?> details = const {},
  }) => auditAs(user?.userId, action, target: target, details: details);

  /// Jak [audit], ale dla wskazanego konta. Przy logowaniu zalogowany
  /// użytkownik (jeśli klient wysłał stary token) nie ma znaczenia:
  /// liczy się konto, na które próbowano się zalogować.
  void auditAs(
    int? userId,
    String action, {
    String? target,
    Map<String, Object?> details = const {},
  }) => (context[_auditKey] as AuditLog?)?.record(
    action,
    userId: userId,
    target: target,
    details: details,
    ip: clientAddress,
    // `this.`: samo `requestId` to middleware o tej nazwie (moduł 1.2).
    requestId: this.requestId,
  );
}

/// `GET /audit`: ostatnia aktywność zalogowanego użytkownika („z jakich
/// adresów logowano się na moje konto?”).
void addAuditRoutes(Router api, AuditLog log) {
  api.methods('/audit', {
    'GET': (Request request) =>
        jsonResponse(log.forUser(request.requiredUser.userId)),
  });
}
