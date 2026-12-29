// Plik: packages/taskboard_server/lib/src/auth/sessions.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../data/transactions.dart';
import 'jwt.dart';

/// Tożsamość z poprawnego tokenu dostępu.
final class AuthUser {
  final int userId;
  final int sessionId;

  const AuthUser({required this.userId, required this.sessionId});
}

/// Sesje urządzeń: krótkie tokeny dostępu (JWT) i długie, rotowane
/// tokeny odświeżania przechowywane w bazie jako skróty.
class SessionService {
  final Database _db;
  final JwtSigner _jwt;
  final DateTime Function() _now;
  final Duration accessTokenTtl;
  final Duration sessionTtl;

  /// Przez tyle od pierwszego użycia token odświeżania można wymienić
  /// jeszcze raz: odpowiedź z nowymi tokenami mogła zginąć w sieci.
  final Duration reuseGrace;
  final _random = Random.secure();

  SessionService(
    this._db,
    this._jwt, {
    this.accessTokenTtl = const Duration(minutes: 15),
    this.sessionTtl = const Duration(days: 30),
    this.reuseGrace = const Duration(seconds: 30),
    DateTime Function()? now,
  }) : _now = now ?? (() => DateTime.now().toUtc());

  /// Nowa sesja po udanym logowaniu.
  TokenPair start(int userId, String device) => _db.transaction(() {
    final now = _now();
    _db.execute(
      'INSERT INTO sessions (user_id, device, created_at, last_used_at, expires_at) '
      'VALUES (?, ?, ?, ?, ?)',
      [userId, device, dateToJson(now), dateToJson(now), _expiry(now)],
    );
    return _issue(userId, _db.lastInsertRowId);
  });

  /// Wymienia token odświeżania na nową parę. `null`: token nieznany,
  /// sesja wygasła albo unieważniona. Ponowne użycie zużytego tokenu
  /// po czasie [reuseGrace] oznacza kradzież — unieważnia całą sesję.
  TokenPair? refresh(String refreshToken) => _db.transaction(() {
    final row = _db.select(
      'SELECT rt.used_at, s.id, s.user_id, s.revoked, s.expires_at '
      'FROM refresh_tokens rt JOIN sessions s ON s.id = rt.session_id '
      'WHERE rt.token_hash = ?',
      [_hash(refreshToken)],
    ).firstOrNull;
    if (row == null) return null;
    final sessionId = row['id'] as int;
    final now = _now();
    if (row['revoked'] == 1 || dateFromJson(row['expires_at']).isBefore(now)) {
      return null;
    }
    final usedAt = switch (row['used_at']) {
      null => null,
      final value => dateFromJson(value),
    };
    if (usedAt != null && now.difference(usedAt) > reuseGrace) {
      // Ten sam token odświeżania drugi raz: ktoś ma jego kopię.
      // Nie wiemy, kto jest prawowitym właścicielem, więc kończymy sesję.
      _db.execute('UPDATE sessions SET revoked = 1 WHERE id = ?', [sessionId]);
      stderr.writeln('Ponowne użycie tokenu odświeżania, sesja $sessionId');
      return null;
    }
    // `coalesce`: powtórzenie nie przedłuża okna tolerancji.
    _db.execute(
      'UPDATE refresh_tokens SET used_at = coalesce(used_at, ?) '
      'WHERE token_hash = ?',
      [dateToJson(now), _hash(refreshToken)],
    );
    _db.execute(
      'UPDATE sessions SET last_used_at = ?, expires_at = ? WHERE id = ?',
      [dateToJson(now), _expiry(now), sessionId],
    );
    return _issue(row['user_id'] as int, sessionId);
  });

  /// Tożsamość z tokenu dostępu albo `null`. Sprawdza też, czy sesja nie
  /// została unieważniona — wylogowanie działa od razu, nie po 15 min.
  AuthUser? authenticate(String accessToken) {
    final claims = _jwt.verify(accessToken, now: _now());
    if (claims case {'sub': final String sub, 'sid': final int sid}) {
      final active = _db.select(
        'SELECT 1 FROM sessions WHERE id = ? AND revoked = 0 AND expires_at > ?',
        [sid, dateToJson(_now())],
      );
      if (active.isEmpty) return null;
      return AuthUser(userId: int.parse(sub), sessionId: sid);
    }
    return null;
  }

  /// Czy sesja nadal działa (nie wygasła i nie została unieważniona).
  bool isActive(int sessionId) => _db.select(
    'SELECT 1 FROM sessions WHERE id = ? AND revoked = 0 AND expires_at > ?',
    [sessionId, dateToJson(_now())],
  ).isNotEmpty;

  List<SessionInfo> list(int userId, {required int currentSessionId}) => [
    for (final row in _db.select(
      'SELECT * FROM sessions WHERE user_id = ? AND revoked = 0 AND expires_at > ? '
      'ORDER BY last_used_at DESC',
      [userId, dateToJson(_now())],
    ))
      SessionInfo(
        id: row['id'] as int,
        device: row['device'] as String,
        createdAt: dateFromJson(row['created_at']),
        lastUsedAt: dateFromJson(row['last_used_at']),
        current: row['id'] == currentSessionId,
      ),
  ];

  /// Unieważnia sesję użytkownika; `false`, gdy nie ma takiej sesji.
  bool revoke(int userId, int sessionId) {
    _db.execute(
      'UPDATE sessions SET revoked = 1 WHERE id = ? AND user_id = ? AND revoked = 0',
      [sessionId, userId],
    );
    return _db.updatedRows > 0;
  }

  /// Wylogowanie ze wszystkich urządzeń.
  void revokeAll(int userId) => _db.execute(
    'UPDATE sessions SET revoked = 1 WHERE user_id = ?',
    [userId],
  );

  TokenPair _issue(int userId, int sessionId) {
    final now = _now();
    final refreshToken = base64Url
        .encode(List<int>.generate(32, (_) => _random.nextInt(256)))
        .replaceAll('=', '');
    _db.execute(
      'INSERT INTO refresh_tokens (token_hash, session_id) VALUES (?, ?)',
      [_hash(refreshToken), sessionId],
    );
    final accessToken = _jwt.sign({
      'sub': '$userId',
      'sid': sessionId,
      'iat': now.millisecondsSinceEpoch ~/ 1000,
      'exp': now.add(accessTokenTtl).millisecondsSinceEpoch ~/ 1000,
    });
    return TokenPair(
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresIn: accessTokenTtl.inSeconds,
    );
  }

  String _expiry(DateTime now) => dateToJson(now.add(sessionTtl));

  static String _hash(String token) =>
      sha256.convert(utf8.encode(token)).toString();
}
