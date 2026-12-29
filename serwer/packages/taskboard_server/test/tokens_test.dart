// Plik: packages/taskboard_server/test/tokens_test.dart
import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_server/taskboard_server.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import 'helpers.dart';

String b64(Object json) =>
    base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');

void main() {
  group('JWT', () {
    final signer = JwtSigner(List.filled(32, 1));
    final now = DateTime.utc(2026, 12, 3, 12);
    final exp =
        now.add(const Duration(minutes: 15)).millisecondsSinceEpoch ~/ 1000;

    test('podpisany token przechodzi weryfikację', () {
      final token = signer.sign({'sub': '7', 'exp': exp});
      expect(token.split('.'), hasLength(3));
      expect(signer.verify(token, now: now), containsPair('sub', '7'));
    });

    test('zmieniona treść albo inny klucz: null', () {
      final token = signer.sign({'sub': '7', 'exp': exp});
      final parts = token.split('.');
      final forged = '${parts[0]}.${b64({'sub': '1', 'exp': exp})}.${parts[2]}';
      expect(signer.verify(forged, now: now), isNull);
      expect(JwtSigner(List.filled(32, 2)).verify(token, now: now), isNull);
    });

    test('"alg": "none" bez podpisu jest odrzucany', () {
      final none = '${b64({'alg': 'none'})}.${b64({'sub': '1', 'exp': exp})}.';
      expect(signer.verify(none, now: now), isNull);
    });

    test('po terminie: null', () {
      final token = signer.sign({'sub': '7', 'exp': exp});
      final later = now.add(const Duration(minutes: 16));
      expect(signer.verify(token, now: later), isNull);
    });

    test('za krótki sekret to błąd', () {
      expect(() => JwtSigner(List.filled(16, 1)), throwsArgumentError);
    });
  });

  group('sesje', () {
    late Database db;
    late SessionService sessions;
    var clock = DateTime.utc(2026, 12, 3, 12);
    late int userId;

    setUp(() async {
      clock = DateTime.utc(2026, 12, 3, 12);
      db = testDatabase();
      sessions = testSessions(db, now: () => clock);
      await testAccounts(db).register(
        const Credentials(email: 'ala@example.com', password: 'hasło ali 123'),
      );
      userId = db.select('SELECT id FROM users').single['id'] as int;
    });

    test('token dostępu wygasa po 15 minutach', () {
      final tokens = sessions.start(userId, 'telefon');
      expect(sessions.authenticate(tokens.accessToken)?.userId, userId);
      clock = clock.add(const Duration(minutes: 16));
      expect(sessions.authenticate(tokens.accessToken), isNull);
    });

    test('odświeżenie daje nowe tokeny, stary refresh jest zużyty', () {
      final first = sessions.start(userId, 'telefon');
      final second = sessions.refresh(first.refreshToken)!;
      expect(second.refreshToken, isNot(first.refreshToken));
      expect(sessions.authenticate(second.accessToken), isNotNull);
      // Odpowiedź zginęła i klient ponawia od razu: sesja trwa.
      clock = clock.add(const Duration(seconds: 10));
      expect(sessions.refresh(first.refreshToken), isNotNull);
      expect(sessions.refresh(second.refreshToken), isNotNull);
    });

    test('ponowne użycie zużytego refresh tokenu kończy sesję', () {
      final first = sessions.start(userId, 'telefon');
      final second = sessions.refresh(first.refreshToken)!;
      // Złodziej (albo błąd klienta) używa starego tokenu odświeżania,
      // już po oknie tolerancji na zgubioną odpowiedź.
      clock = clock.add(const Duration(seconds: 31));
      expect(sessions.refresh(first.refreshToken), isNull);
      // Cała sesja jest unieważniona, także dla prawowitego właściciela.
      expect(sessions.refresh(second.refreshToken), isNull);
      expect(sessions.authenticate(second.accessToken), isNull);
    });

    test('wylogowanie działa od razu, nie po wygaśnięciu tokenu', () {
      final phone = sessions.start(userId, 'telefon');
      final laptop = sessions.start(userId, 'laptop');
      final user = sessions.authenticate(phone.accessToken)!;
      expect(sessions.revoke(userId, user.sessionId), isTrue);
      expect(sessions.authenticate(phone.accessToken), isNull);
      expect(sessions.authenticate(laptop.accessToken), isNotNull);
    });

    test('lista sesji oznacza bieżącą', () {
      final phone = sessions.start(userId, 'telefon');
      sessions.start(userId, 'laptop');
      final current = sessions.authenticate(phone.accessToken)!.sessionId;
      final list = sessions.list(userId, currentSessionId: current);
      expect(
        {for (final s in list) s.device: s.current},
        {'telefon': true, 'laptop': false},
      );
    });

    test('sesja wygasa po 30 dniach bez odświeżania', () {
      final tokens = sessions.start(userId, 'telefon');
      clock = clock.add(const Duration(days: 31));
      expect(sessions.refresh(tokens.refreshToken), isNull);
    });
  });
}
