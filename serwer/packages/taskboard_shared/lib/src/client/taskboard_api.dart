// Plik: packages/taskboard_shared/lib/src/client/taskboard_api.dart
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../api.dart';
import '../app_version.dart';
import '../auth.dart';
import '../models/attachment.dart';
import '../models/device.dart';
import '../models/page.dart';
import '../models/project.dart';
import '../models/sync.dart';
import 'idempotency_key.dart';
import '../models/task.dart';
import '../problem.dart';

/// Błąd zwrócony przez API: status `4xx` albo `5xx` z opisem [problem].
final class ApiException implements Exception {
  final Problem problem;

  const ApiException(this.problem);

  int get status => problem.status;

  /// Serwer nie obsługuje już tej wersji aplikacji (moduł 6.1).
  bool get upgradeRequired => problem.type == upgradeRequiredType;

  @override
  String toString() => problem.toString();
}

/// Gdzie klient trzyma tokeny: w pamięci, w pliku (CLI), w bezpiecznym
/// magazynie systemu (aplikacja Flutter).
abstract interface class TokenStore {
  Future<TokenPair?> read();
  Future<void> write(TokenPair? tokens);
}

class MemoryTokenStore implements TokenStore {
  TokenPair? _tokens;

  @override
  Future<TokenPair?> read() async => _tokens;

  @override
  Future<void> write(TokenPair? tokens) async => _tokens = tokens;
}

/// Typowany klient API tablicy zadań. Działa wszędzie, gdzie działa
/// `package:http`: w CLI, na serwerze, w aplikacji Flutter i w webie.
///
/// Dokłada token dostępu do żądań, a po `401` raz odświeża tokeny
/// i ponawia żądanie.
class TaskboardApi {
  final Uri baseUrl;
  final http.Client _http;
  final TokenStore tokens;

  /// Wersja aplikacji wysyłana w każdym żądaniu (moduł 6.1).
  final String? appVersion;

  /// Ponawianie po błędzie sieci, przekroczeniu czasu albo `503`
  /// (moduł 6.3): najwyżej [maxAttempts] prób, pierwsza przerwa
  /// [retryDelay], każda następna dwa razy dłuższa.
  final int maxAttempts;
  final Duration retryDelay;
  final Duration timeout;

  /// Trwające odświeżanie, wspólne dla wszystkich żądań, które w tym
  /// samym czasie dostały `401`.
  Future<bool>? _refreshing;

  TaskboardApi(
    this.baseUrl, {
    http.Client? client,
    TokenStore? tokens,
    this.appVersion,
    this.maxAttempts = 3,
    this.retryDelay = const Duration(milliseconds: 200),
    this.timeout = const Duration(seconds: 15),
  }) : _http = client ?? http.Client(),
       tokens = tokens ?? MemoryTokenStore();

  void close() => _http.close();

  Future<Map<String, Object?>> health() async =>
      await _send('GET', healthPath) as Map<String, Object?>;

  Future<Map<String, Object?>> info() async =>
      await _send('GET', infoPath) as Map<String, Object?>;

  /// Rejestracja; zwraca komunikat dla użytkownika.
  Future<String> register(Credentials credentials) async =>
      ((await _send('POST', '$apiPrefix/auth/register', credentials.toJson())
              as Map)['message']
          as String);

  Future<void> verifyEmail(String token) => _send(
    'POST',
    '$apiPrefix/auth/verify-email',
    TokenConfirmation(token).toJson(),
  );

  Future<void> requestPasswordReset(String email) => _send(
    'POST',
    '$apiPrefix/auth/password-reset',
    PasswordResetRequest(email).toJson(),
  );

  Future<void> resetPassword(String token, String password) => _send(
    'POST',
    '$apiPrefix/auth/password-reset/confirm',
    TokenConfirmation(token, password: password).toJson(),
  );

  Future<void> login(LoginRequest request) async => tokens.write(
    TokenPair.fromJson(
      await _send('POST', '$apiPrefix/auth/login', request.toJson())
          as Map<String, Object?>,
    ),
  );

  /// Logowanie ID tokenem od zewnętrznego dostawcy tożsamości.
  Future<void> loginWithIdToken(OidcLoginRequest request) async => tokens.write(
    TokenPair.fromJson(
      await _send('POST', '$apiPrefix/auth/oidc', request.toJson())
          as Map<String, Object?>,
    ),
  );

  /// Wylogowuje bieżące urządzenie. Tokeny znikają lokalnie nawet wtedy,
  /// gdy serwer jest nieosiągalny.
  Future<void> logout() async {
    try {
      await _send('POST', '$apiPrefix/auth/logout');
    } finally {
      await tokens.write(null);
    }
  }

  Future<void> logoutEverywhere() async {
    await _send('POST', '$apiPrefix/auth/logout-all');
    await tokens.write(null);
  }

  Future<List<SessionInfo>> listSessions() async => [
    for (final s in await _send('GET', '$apiPrefix/auth/sessions') as List)
      SessionInfo.fromJson(s as Map<String, Object?>),
  ];

  Future<void> revokeSession(int id) =>
      _send('DELETE', '$apiPrefix/auth/sessions/$id');

  Future<List<Project>> listProjects() async => [
    for (final p in await _send('GET', '$apiPrefix/projects') as List)
      Project.fromJson(p as Map<String, Object?>),
  ];

  /// [idempotencyKey]: patrz [createTask].
  Future<Project> createProject(
    NewProject input, {
    String? idempotencyKey,
  }) async => Project.fromJson(
    await _sendWith(
      'POST',
      '$apiPrefix/projects',
      body: input.toJson(),
      idempotencyKey: idempotencyKey ?? newIdempotencyKey(),
    ) as Map<String, Object?>,
  );

  Future<void> deleteProject(int id) =>
      _send('DELETE', '$apiPrefix/projects/$id');

  Future<List<Member>> listMembers(int projectId) async => [
    for (final m
        in await _send('GET', '$apiPrefix/projects/$projectId/members') as List)
      Member.fromJson(m as Map<String, Object?>),
  ];

  /// Dodaje członka albo zmienia jego rolę (wymaga roli właściciela).
  Future<Member> setMember(int projectId, MemberRequest request) async =>
      Member.fromJson(
        await _send(
          'POST',
          '$apiPrefix/projects/$projectId/members',
          request.toJson(),
        ) as Map<String, Object?>,
      );

  Future<void> removeMember(int projectId, int userId) =>
      _send('DELETE', '$apiPrefix/projects/$projectId/members/$userId');

  Future<Page<Task>> listTasks(
    int projectId, {
    bool? done,
    String? search,
    String? cursor,
    int? limit,
  }) async {
    final query = {
      if (done != null) 'done': '$done',
      'q': ?search,
      'cursor': ?cursor,
      if (limit != null) 'limit': '$limit',
    };
    final path = Uri(
      path: '$apiPrefix/projects/$projectId/tasks',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
    return Page.fromJson(
      await _send('GET', path) as Map<String, Object?>,
      Task.fromJson,
    );
  }

  Future<Task> getTask(int id) async => Task.fromJson(
    await _send('GET', '$apiPrefix/tasks/$id') as Map<String, Object?>,
  );

  /// Klucz idempotencji pozwala bezpiecznie ponowić żądanie, którego
  /// odpowiedź zginęła. Bez podanego klucza każde wywołanie dostaje nowy:
  /// chroni to ponowienia w obrębie wywołania. Kto ponawia operację
  /// później (kolejka offline), podaje zapamiętany klucz.
  Future<Task> createTask(
    int projectId,
    NewTask input, {
    String? idempotencyKey,
  }) async => Task.fromJson(
    await _sendWith(
      'POST',
      '$apiPrefix/projects/$projectId/tasks',
      body: input.toJson(),
      idempotencyKey: idempotencyKey ?? newIdempotencyKey(),
    ) as Map<String, Object?>,
  );

  Future<Task> updateTask(int id, TaskPatch patch) async => Task.fromJson(
    await _send('PATCH', '$apiPrefix/tasks/$id', patch.toJson())
        as Map<String, Object?>,
  );

  Future<void> deleteTask(int id) => _send('DELETE', '$apiPrefix/tasks/$id');

  /// Ostatnia aktywność na koncie z logu audytowego (moduł 8.1).
  Future<List<Map<String, Object?>>> activity() async => [
    for (final entry in await _send('GET', '$apiPrefix/audit') as List)
      entry as Map<String, Object?>,
  ];

  /// Urządzenia do powiadomień (moduł 6.4).
  Future<List<Device>> listDevices() async => [
    for (final d in await _send('GET', '$apiPrefix/devices') as List)
      Device.fromJson(d as Map<String, Object?>),
  ];

  Future<DeviceRegistration> registerDevice(NewDevice device) async =>
      DeviceRegistration.fromJson(
        await _send('POST', '$apiPrefix/devices', device.toJson())
            as Map<String, Object?>,
      );

  Future<void> removeDevice(int id) =>
      _send('DELETE', '$apiPrefix/devices/$id');

  /// Zmiany w projekcie od numeru [since]; bez niego pełny stan (moduł 6.2).
  Future<ProjectChanges> getChanges(int projectId, {int? since}) async =>
      ProjectChanges.fromJson(
        await _send(
          'GET',
          Uri(
            path: '$apiPrefix/projects/$projectId/changes',
            queryParameters: {'since': ?since?.toString()},
          ).toString(),
        ) as Map<String, Object?>,
      );

  Future<List<Attachment>> listAttachments(int taskId) async => [
    for (final a
        in await _send('GET', '$apiPrefix/tasks/$taskId/attachments') as List)
      Attachment.fromJson(a as Map<String, Object?>),
  ];

  /// Wysyła plik jako `multipart/form-data` w polu `file`.
  Future<Attachment> uploadAttachment(
    int taskId,
    String filename,
    List<int> bytes,
  ) async {
    http.BaseRequest build() =>
        http.MultipartRequest(
            'POST',
            baseUrl.resolve('$apiPrefix/tasks/$taskId/attachments'),
          )
          ..files.add(
            http.MultipartFile.fromBytes('file', bytes, filename: filename),
          );
    return Attachment.fromJson(
      await _sendRequest(build) as Map<String, Object?>,
    );
  }

  /// Wysyła żądanie i zwraca zdekodowaną treść odpowiedzi (albo `null`).
  /// Dla statusów `4xx`/`5xx` rzuca [ApiException].
  Future<Object?> _send(String method, String path, [Object? body]) =>
      _sendWith(method, path, body: body);

  Future<Object?> _sendWith(
    String method,
    String path, {
    Object? body,
    String? idempotencyKey,
  }) {
    http.BaseRequest build() {
      final request = http.Request(method, baseUrl.resolve(path));
      if (idempotencyKey != null) {
        request.headers[idempotencyKeyHeader] = idempotencyKey;
      }
      if (body != null) {
        request.headers['content-type'] = 'application/json; charset=utf-8';
        request.body = jsonEncode(body);
      }
      return request;
    }

    return _sendRequest(build);
  }

  /// [build] tworzy żądanie od nowa: wysłanego `BaseRequest` nie da się
  /// wysłać drugi raz, a po odświeżeniu tokenów ponawiamy żądanie.
  Future<Object?> _sendRequest(http.BaseRequest Function() build) async {
    final first = build();
    // 401 z logowania czy odświeżania to ostateczna odpowiedź.
    final retryable = !{
      '$apiPrefix/auth/login',
      '$apiPrefix/auth/oidc',
      '$apiPrefix/auth/refresh',
    }.contains(first.url.path);
    // Logowanie idzie bez starego tokenu: serwer odrzuciłby nieważny, zanim
    // w ogóle sprawdzi hasło.
    final used = retryable ? await tokens.read() : null;
    var response = await _sendWithRetries(build, used);
    if (response.statusCode == 401 && used != null && retryable) {
      final current = await tokens.read();
      // Ktoś już odświeżył tokeny, gdy to żądanie było w drodze: wystarczy
      // je ponowić. Inaczej odświeżamy sami (jedno odświeżanie naraz).
      if (current == null || current.accessToken == used.accessToken) {
        await _refreshTokens();
      }
      // Po udanym odświeżeniu ponawiamy z nowym tokenem. Po nieudanym
      // tokenów już nie ma: ponawiamy bez nich, bo żądanie mogło być
      // publiczne (np. rejestracja), a odrzucił je tylko nieważny token.
      response = await _sendWithRetries(build, await tokens.read());
    }
    final text = utf8.decode(response.bodyBytes);
    if (response.statusCode >= 400) {
      throw ApiException(_problemFrom(response, text));
    }
    return text.isEmpty ? null : jsonDecode(text);
  }

  static const _idempotentMethods = {'GET', 'HEAD', 'PUT', 'DELETE'};
  final _jitter = Random();

  /// Ponawia żądanie, ale tylko gdy powtórzenie jest bezpieczne: metody
  /// idempotentne i `POST` z kluczem idempotencji. Zwykły `POST` po
  /// utracie odpowiedzi mógł się już wykonać; drugi utworzyłby duplikat.
  Future<http.Response> _sendWithRetries(
    http.BaseRequest Function() build,
    TokenPair? tokens,
  ) async {
    for (var attempt = 1; ; attempt++) {
      final request = build();
      final last =
          attempt >= maxAttempts ||
          !(_idempotentMethods.contains(request.method) ||
              request.headers.containsKey(idempotencyKeyHeader));
      try {
        final response = await _sendOnce(request, tokens).timeout(timeout);
        if (response.statusCode != 503 || last) return response;
      } on http.ClientException {
        if (last) rethrow;
      } on TimeoutException {
        // Przekroczenie czasu nie przerywa żądania: serwer mógł je wykonać.
        if (last) rethrow;
      }
      final delay = retryDelay * pow(2, attempt - 1);
      await Future<void>.delayed(delay * (0.5 + _jitter.nextDouble() * 0.5));
    }
  }

  Future<http.Response> _sendOnce(
    http.BaseRequest request,
    TokenPair? tokens,
  ) async {
    request.headers['accept'] = 'application/json';
    if (appVersion case final version?) {
      request.headers[appVersionHeader] = version;
    }
    if (tokens != null) {
      request.headers['authorization'] = 'Bearer ${tokens.accessToken}';
    }
    return http.Response.fromStream(await _http.send(request));
  }

  /// Odświeża tokeny (np. gdy kanał na żywo odrzucił token). `false`:
  /// sesja się skończyła, trzeba zalogować się ponownie.
  Future<bool> refreshSession() => _refreshTokens();

  /// Jedno odświeżanie naraz: równoczesne wywołania dostają ten sam
  /// `Future`. Dwa odświeżenia tym samym tokenem serwer uznałby za
  /// kradzież tokenu i zakończyłby sesję.
  Future<bool> _refreshTokens() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<bool> _refresh() async {
    final current = await tokens.read();
    if (current == null) return false;
    final request = http.Request(
      'POST',
      baseUrl.resolve('$apiPrefix/auth/refresh'),
    );
    request.headers['content-type'] = 'application/json; charset=utf-8';
    request.body = jsonEncode(RefreshRequest(current.refreshToken).toJson());
    final response = await _sendOnce(request, null).timeout(timeout);
    if (response.statusCode == 401) {
      await tokens.write(null); // sesja się skończyła: trzeba się zalogować
      return false;
    }
    if (response.statusCode != 200) {
      // Np. 503 z proxy: serwer ma kłopot, ale sesja może być ważna.
      throw ApiException(
        _problemFrom(response, utf8.decode(response.bodyBytes)),
      );
    }
    await tokens.write(
      TokenPair.fromJson(jsonDecode(response.body) as Map<String, Object?>),
    );
    return true;
  }

  Problem _problemFrom(http.Response response, String text) {
    final type = response.headers['content-type'] ?? '';
    if (type.startsWith(problemContentType)) {
      return Problem.fromJson(jsonDecode(text) as Map<String, Object?>);
    }
    // Błąd spoza naszego API, np. z proxy: budujemy opis ze statusu.
    return Problem(
      title: response.reasonPhrase ?? 'Błąd HTTP',
      status: response.statusCode,
      detail: text.isEmpty ? null : text,
    );
  }
}
