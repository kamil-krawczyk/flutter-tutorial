// Plik: packages/taskboard_server/test/client_auth_test.dart
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import 'client_test.dart' show clientFor;
import 'helpers.dart';

void main() {
  late TaskboardApi api;
  late List<String> paths; // ścieżki żądań, które dotarły do serwera
  var clock = DateTime.utc(2026, 12, 3, 12);

  setUp(() async {
    clock = DateTime.utc(2026, 12, 3, 12);
    final db = testDatabase();
    final server = clientFor(
      testHandler(
        db: db,
        sessions: testSessions(db, now: () => clock),
      ),
    );
    paths = [];
    api = TaskboardApi(
      Uri.parse('http://localhost'),
      client: MockClient((request) async {
        paths.add(request.url.path);
        // Kopia: sfinalizowanego żądania nie da się wysłać drugi raz.
        final copy = http.Request(request.method, request.url)
          ..headers.addAll(request.headers)
          ..bodyBytes = request.bodyBytes;
        return http.Response.fromStream(await server.send(copy));
      }),
    );
    await api.register(
      const Credentials(email: 'ala@example.com', password: 'hasło ali 123'),
    );
    await api.login(
      const LoginRequest(
        Credentials(email: 'ala@example.com', password: 'hasło ali 123'),
        device: 'test',
      ),
    );
    paths.clear();
  });

  test('po wygaśnięciu tokenu: jedno odświeżenie dla wielu żądań', () async {
    clock = clock.add(const Duration(minutes: 16));
    final results = await Future.wait([
      api.listProjects(),
      api.listProjects(),
      api.listSessions(),
    ]);
    expect(results, hasLength(3));
    expect(paths.where((p) => p == '/api/auth/refresh'), hasLength(1));
  });

  test('zakończona sesja: 401 i wyczyszczone tokeny', () async {
    await api.logoutEverywhere();
    await expectLater(
      api.listProjects(),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
    );
    expect(await api.tokens.read(), isNull);
  });

  test('wygasła sesja: odświeżenie się nie udaje, tokeny znikają', () async {
    clock = clock.add(const Duration(days: 31));
    await expectLater(api.listProjects(), throwsA(isA<ApiException>()));
    expect(await api.tokens.read(), isNull);
  });

  test('nieważne tokeny w magazynie nie blokują rejestracji', () async {
    // Np. plik sesji z poprzedniej instalacji serwera.
    await api.tokens.write(
      const TokenPair(
        accessToken: 'stary',
        refreshToken: 'stary',
        expiresIn: 1,
      ),
    );
    expect(
      await api.register(
        const Credentials(email: 'olek@example.com', password: 'hasło olka 12'),
      ),
      startsWith('Sprawdź skrzynkę'),
    );
    expect(await api.tokens.read(), isNull);
  });
}
