// Plik: packages/taskboard_server/lib/src/auth/accounts.dart
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../data/transactions.dart';
import 'login_throttle.dart';
import 'mailer.dart';
import 'oidc.dart';
import 'passwords.dart';

/// Zalogowany (albo właśnie zarejestrowany) użytkownik.
final class User {
  final int id;
  final String email;
  final bool emailVerified;

  const User({
    required this.id,
    required this.email,
    required this.emailVerified,
  });
}

/// Wynik próby logowania.
sealed class LoginResult {
  const LoginResult();
}

final class LoginSucceeded extends LoginResult {
  final User user;
  const LoginSucceeded(this.user);
}

final class LoginFailed extends LoginResult {
  /// Konto, na które próbowano się zalogować (`null`: nie ma takiego).
  /// Tylko do logu audytowego: klient dostaje ten sam komunikat zawsze.
  final int? accountId;
  const LoginFailed([this.accountId]);
}

final class LoginThrottled extends LoginResult {
  final Duration retryAfter;
  const LoginThrottled(this.retryAfter);
}

/// Rejestracja, weryfikacja e-maila, reset hasła i sprawdzanie haseł.
class AccountService {
  final Database _db;
  final PasswordHasher _hasher;
  final Mailer _mailer;
  final LoginThrottle _throttle;
  final DateTime Function() _now;

  /// Adres aplikacji, z którego budujemy linki w e-mailach.
  final String publicUrl;

  final _random = Random.secure();
  String? _dummyHash;

  AccountService(
    this._db, {
    required this._hasher,
    required this._mailer,
    LoginThrottle? throttle,
    this.publicUrl = 'http://localhost:$defaultPort',
    DateTime Function()? now,
  }) : _throttle = throttle ?? LoginThrottle(),
       _now = now ?? (() => DateTime.now().toUtc());

  /// Rejestruje konto. Gdy adres jest już zajęty, NIE zgłasza błędu
  /// (to zdradziłoby, kto ma konto), tylko wysyła właścicielowi e-mail.
  Future<void> register(Credentials credentials) async {
    final email = normalizeEmail(credentials.email);
    final existing = _userByEmail(email);
    if (existing != null) {
      await _mailer.send(
        Email(
          to: email,
          subject: 'Próba rejestracji',
          body:
              'Ktoś próbował założyć konto na ten adres, ale konto już '
              'istnieje. Jeśli to Ty, zaloguj się albo zresetuj hasło.',
        ),
      );
      return;
    }
    final hash = await _hasher.hash(credentials.password);
    final userId = _db.transaction(() {
      // Ponowne sprawdzenie w transakcji: między odczytem a zapisem było
      // await (haszowanie), więc ktoś mógł w tym czasie zarejestrować adres.
      if (_userByEmail(email) != null) return null;
      _db.execute(
        'INSERT INTO users (email, password_hash, created_at) VALUES (?, ?, ?)',
        [email, hash, dateToJson(_now())],
      );
      return _db.lastInsertRowId;
    });
    if (userId == null) return;
    final token = _issueToken(userId, 'verify_email', const Duration(days: 1));
    await _mailer.send(
      Email(
        to: email,
        subject: 'Potwierdź adres e-mail',
        body:
            'Kliknij: $publicUrl/verify-email?token=$token\n'
            'Link jest ważny 24 godziny.',
      ),
    );
  }

  /// Potwierdza adres e-mail. Zwraca `false` dla złego albo zużytego tokenu.
  bool verifyEmail(String token) => _db.transaction(() {
    final userId = _consumeToken(token, 'verify_email');
    if (userId == null) return false;
    _db.execute('UPDATE users SET email_verified = 1 WHERE id = ?', [userId]);
    return true;
  });

  /// Wysyła link do resetu hasła, jeśli konto istnieje. Odpowiedź dla
  /// klienta jest zawsze taka sama.
  Future<void> requestPasswordReset(String email) async {
    final user = _userByEmail(normalizeEmail(email));
    if (user == null) return;
    final token = _issueToken(
      user.id,
      'reset_password',
      const Duration(hours: 1),
    );
    await _mailer.send(
      Email(
        to: user.email,
        subject: 'Reset hasła',
        body:
            'Nowe hasło ustawisz tu: $publicUrl/reset-password?token=$token\n'
            'Link jest ważny godzinę. Jeśli to nie Ty, zignoruj tę wiadomość.',
      ),
    );
  }

  /// Ustawia nowe hasło. Zwraca `false` dla złego albo zużytego tokenu.
  Future<bool> resetPassword(String token, String newPassword) async {
    final hash = await _hasher.hash(newPassword);
    return _db.transaction(() {
      final userId = _consumeToken(token, 'reset_password');
      if (userId == null) return false;
      _db.execute('UPDATE users SET password_hash = ? WHERE id = ?', [
        hash,
        userId,
      ]);
      // Reset unieważnia wszystkie pozostałe linki resetu tego konta
      // i wylogowuje wszystkie urządzenia: jeśli ktoś znał stare hasło,
      // jego sesje przestają działać.
      _db.execute(
        "DELETE FROM account_tokens WHERE user_id = ? AND purpose = 'reset_password'",
        [userId],
      );
      _db.execute('UPDATE sessions SET revoked = 1 WHERE user_id = ?', [
        userId,
      ]);
      return true;
    });
  }

  /// Sprawdza e-mail i hasło, z limitem prób na konto i na [clientKey]
  /// (np. adres IP).
  Future<LoginResult> authenticate(
    Credentials credentials, {
    required String clientKey,
  }) async {
    final email = normalizeEmail(credentials.email);
    final keys = ['email:$email', 'client:$clientKey'];
    final wait = keys.map(_throttle.retryAfter).reduce((a, b) => a > b ? a : b);
    if (wait > Duration.zero) return LoginThrottled(wait);
    // Porażkę zapisujemy z góry, przed pierwszym `await`. Inaczej próby
    // wysłane równolegle przeszłyby przez sprawdzenie wszystkie naraz.
    keys.forEach(_throttle.recordFailure);

    final row = _db.select(
      'SELECT id, email, email_verified, password_hash FROM users WHERE email = ?',
      [email],
    ).firstOrNull;
    // Bez konta i tak liczymy skrót (atrapy): czas odpowiedzi nie zdradza,
    // czy adres jest zarejestrowany.
    final hash = row?['password_hash'] as String? ?? await _dummy();
    final ok = await _hasher.verify(credentials.password, hash);
    if (row == null || !ok) {
      return LoginFailed(row?['id'] as int?);
    }
    _throttle.recordSuccess(keys.first);
    // Klientowi cofamy tylko tę jedną próbę. Wyzerowanie licznika pozwoliłoby
    // zgadywać cudze hasła, logując się co kilka prób na własne konto.
    _throttle.undoFailure(keys.last);
    if (_hasher.needsRehash(hash)) {
      final newHash = await _hasher.hash(credentials.password);
      _db.execute('UPDATE users SET password_hash = ? WHERE id = ?', [
        newHash,
        row['id'],
      ]);
    }
    return LoginSucceeded(_user(row));
  }

  /// Konto dla tożsamości od zewnętrznego dostawcy: istniejące powiązanie,
  /// konto z tym samym (potwierdzonym!) adresem albo nowe konto.
  /// `null`, gdy dostawca nie potwierdził adresu e-mail.
  User? loginWithIdentity(OidcIdentity identity) => _db.transaction(() {
    final linked = _db.select(
      'SELECT u.* FROM user_identities i JOIN users u ON u.id = i.user_id '
      'WHERE i.issuer = ? AND i.subject = ?',
      [identity.issuer, identity.subject],
    ).firstOrNull;
    if (linked != null) return _user(linked);

    // Łączenie po adresie e-mail tylko wtedy, gdy dostawca go potwierdził.
    // Inaczej ktoś mógłby założyć u dostawcy konto z cudzym adresem
    // i przejąć konto w tablicy zadań.
    if (!identity.emailVerified) return null;
    final email = normalizeEmail(identity.email);
    final existing = _userByEmail(email);
    final int userId;
    if (existing != null) {
      userId = existing.id;
      if (!existing.emailVerified) _takeOver(userId);
    } else {
      // Konto bez hasła: skrót '!' nie pasuje do żadnego hasła. Hasło
      // można później ustawić przez reset hasła.
      _db.execute(
        "INSERT INTO users (email, password_hash, email_verified, created_at) "
        "VALUES (?, '!', 1, ?)",
        [email, dateToJson(_now())],
      );
      userId = _db.lastInsertRowId;
    }
    _db.execute(
      'INSERT INTO user_identities (issuer, subject, user_id) VALUES (?, ?, ?)',
      [identity.issuer, identity.subject, userId],
    );
    return userById(userId);
  });

  /// Oddaje niepotwierdzone konto właścicielowi adresu. Założył je nie
  /// wiadomo kto, więc odbieramy mu każdą drogę powrotu: hasło, linki
  /// z e-maili, trwające sesje i urządzenia do powiadomień.
  void _takeOver(int userId) {
    _db
      ..execute(
        "UPDATE users SET email_verified = 1, password_hash = '!' WHERE id = ?",
        [userId],
      )
      ..execute('DELETE FROM account_tokens WHERE user_id = ?', [userId])
      ..execute('UPDATE sessions SET revoked = 1 WHERE user_id = ?', [userId])
      ..execute('DELETE FROM devices WHERE user_id = ?', [userId]);
  }

  User? userById(int id) => _db
      .select('SELECT * FROM users WHERE id = ?', [id])
      .map(_user)
      .firstOrNull;

  User? _userByEmail(String email) => _db
      .select('SELECT * FROM users WHERE email = ?', [email])
      .map(_user)
      .firstOrNull;

  /// Losowy token dla e-maila; w bazie zapisujemy tylko jego skrót.
  String _issueToken(int userId, String purpose, Duration validFor) {
    final token = base64Url
        .encode(List<int>.generate(32, (_) => _random.nextInt(256)))
        .replaceAll('=', '');
    _db.execute(
      'INSERT INTO account_tokens (token_hash, user_id, purpose, expires_at) '
      'VALUES (?, ?, ?, ?)',
      [_sha256(token), userId, purpose, dateToJson(_now().add(validFor))],
    );
    return token;
  }

  /// Zużywa token: zwraca id użytkownika i usuwa token, albo `null`.
  int? _consumeToken(String token, String purpose) {
    final row = _db.select(
      'DELETE FROM account_tokens '
      'WHERE token_hash = ? AND purpose = ? AND expires_at > ? '
      'RETURNING user_id',
      [_sha256(token), purpose, dateToJson(_now())],
    ).firstOrNull;
    return row?['user_id'] as int?;
  }

  Future<String> _dummy() async =>
      _dummyHash ??= await _hasher.hash('atrapa-${_random.nextInt(1 << 32)}');

  static String _sha256(String token) =>
      sha256.convert(utf8.encode(token)).toString();

  static User _user(Row row) => User(
    id: row['id'] as int,
    email: row['email'] as String,
    emailVerified: row['email_verified'] == 1,
  );
}
