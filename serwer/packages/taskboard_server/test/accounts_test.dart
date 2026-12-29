// Plik: packages/taskboard_server/test/accounts_test.dart
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_server/src/auth/accounts.dart';
import 'package:taskboard_server/src/auth/login_throttle.dart';
import 'package:taskboard_server/src/auth/passwords.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import 'helpers.dart';

const ala = Credentials(
  email: ' Ala@Example.com ',
  password: 'długie hasło ali',
);

/// Token z linku w ostatnim e-mailu.
String tokenFrom(MemoryMailer mailer) =>
    RegExp(r'token=([A-Za-z0-9_-]+)').firstMatch(mailer.sent.last.body)![1]!;

void main() {
  late Database db;
  late MemoryMailer mailer;
  late AccountService accounts;
  var clock = DateTime.utc(2026, 12, 3, 12);

  setUp(() {
    db = testDatabase();
    mailer = MemoryMailer();
    clock = DateTime.utc(2026, 12, 3, 12);
    accounts = testAccounts(db, mailer: mailer, now: () => clock);
  });

  Future<LoginResult> login(String password, {String client = 'ip-1'}) =>
      accounts.authenticate(
        Credentials(email: 'ala@example.com', password: password),
        clientKey: client,
      );

  test('rejestracja: normalizacja adresu, e-mail z linkiem', () async {
    await accounts.register(ala);
    expect(mailer.sent.single.to, 'ala@example.com');
    expect(mailer.sent.single.subject, 'Potwierdź adres e-mail');
    final hash = db
        .select('SELECT password_hash FROM users')
        .single['password_hash'];
    expect(hash, startsWith(r'$argon2id$'));
  });

  test('ponowna rejestracja nie zdradza, że konto istnieje', () async {
    await accounts.register(ala);
    await accounts.register(ala); // brak wyjątku, brak drugiego konta
    expect(db.select('SELECT count(*) AS n FROM users').single['n'], 1);
    expect(mailer.sent.last.subject, 'Próba rejestracji');
  });

  test('weryfikacja e-maila: token jednorazowy i z terminem', () async {
    await accounts.register(ala);
    final token = tokenFrom(mailer);
    expect(accounts.verifyEmail('zły-token'), isFalse);
    expect(accounts.verifyEmail(token), isTrue);
    expect(accounts.verifyEmail(token), isFalse); // drugi raz nie działa
    final result = await login('długie hasło ali');
    expect((result as LoginSucceeded).user.emailVerified, isTrue);
  });

  test('przeterminowany token nie działa', () async {
    await accounts.register(ala);
    clock = clock.add(const Duration(days: 2));
    expect(accounts.verifyEmail(tokenFrom(mailer)), isFalse);
  });

  test('reset hasła', () async {
    await accounts.register(ala);
    await accounts.requestPasswordReset('ALA@example.com');
    final token = tokenFrom(mailer);
    expect(await accounts.resetPassword(token, 'nowe długie hasło'), isTrue);
    expect(await accounts.resetPassword(token, 'jeszcze inne hasło'), isFalse);
    expect(await login('długie hasło ali'), isA<LoginFailed>());
    expect(await login('nowe długie hasło'), isA<LoginSucceeded>());
  });

  test('reset dla nieistniejącego konta: nic się nie dzieje', () async {
    await accounts.requestPasswordReset('nikt@example.com');
    expect(mailer.sent, isEmpty);
  });

  test('w bazie tylko skróty tokenów', () async {
    await accounts.register(ala);
    final stored = db
        .select('SELECT token_hash FROM account_tokens')
        .single['token_hash'];
    expect(stored, isNot(tokenFrom(mailer)));
  });

  test('limit prób logowania', () async {
    await accounts.register(ala);
    for (var i = 0; i < 5; i++) {
      expect(await login('złe hasło'), isA<LoginFailed>());
    }
    // Szósta próba: nawet poprawne hasło musi poczekać.
    final throttled = await login('długie hasło ali');
    expect(throttled, isA<LoginThrottled>());
    // Inny klient też, bo limit dotyczy także konta.
    expect(
      await login('długie hasło ali', client: 'ip-2'),
      isA<LoginThrottled>(),
    );
  });

  test('LoginThrottle: opóźnienie rośnie wykładniczo', () {
    var now = DateTime.utc(2026);
    final throttle = LoginThrottle(freeAttempts: 2, now: () => now);
    for (var i = 0; i < 2; i++) {
      throttle.recordFailure('k');
    }
    expect(throttle.retryAfter('k'), const Duration(seconds: 1));
    throttle.recordFailure('k');
    expect(throttle.retryAfter('k'), const Duration(seconds: 2));
    now = now.add(const Duration(seconds: 2));
    expect(throttle.retryAfter('k'), Duration.zero);
    throttle.recordSuccess('k');
    expect(throttle.retryAfter('k'), Duration.zero);
  });

  test('słabsze parametry są podnoszone przy logowaniu', () async {
    await accounts.register(ala);
    final stronger = AccountService(
      db,
      hasher: PasswordHasher(const Argon2Params(memoryKib: 128, iterations: 1)),
      mailer: mailer,
    );
    await stronger.authenticate(
      const Credentials(email: 'ala@example.com', password: 'długie hasło ali'),
      clientKey: 'x',
    );
    final hash = db
        .select('SELECT password_hash FROM users')
        .single['password_hash'];
    expect(hash, contains(r'm=128,'));
  });
}
