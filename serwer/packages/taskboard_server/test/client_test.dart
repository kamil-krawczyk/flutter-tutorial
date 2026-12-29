// Plik: packages/taskboard_server/test/client_test.dart
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shelf/shelf.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// Klient HTTP, który zamiast sieci wywołuje handler shelf bezpośrednio.
http.Client clientFor(Handler handler) => MockClient((request) async {
  final response = await handler(
    Request(
      request.method,
      request.url,
      headers: request.headers,
      body: request.bodyBytes,
    ),
  );
  return http.Response.bytes(
    await response.read().expand((chunk) => chunk).toList(),
    response.statusCode,
    headers: response.headers,
  );
});

void main() {
  late TaskboardApi api;

  setUp(() async {
    final handler = await loggedInHandler();
    api = TaskboardApi(
      Uri.parse('http://localhost:8080'),
      client: clientFor(handler),
    );
  });

  test('typowany klient: pełny scenariusz', () async {
    final project = await api.createProject(const NewProject(name: 'Dom'));
    final task = await api.createTask(
      project.id,
      NewTask(title: 'Kupić mleko', due: DateTime.utc(2026, 12, 24)),
    );
    final updated = await api.updateTask(
      task.id,
      const TaskPatch(done: true, due: (value: null)),
    );
    expect(updated.done, isTrue);
    expect(updated.due, isNull);

    final page = await api.listTasks(project.id, done: true);
    expect(page.items.single.id, task.id);
  });

  test('błędy API jako ApiException z opisem', () async {
    final project = await api.createProject(const NewProject(name: 'Dom'));
    await expectLater(
      api.createTask(project.id, const NewTask(title: '')),
      throwsA(
        isA<ApiException>()
            .having((e) => e.status, 'status', 422)
            .having((e) => e.problem.errors.single.field, 'pole', 'title'),
      ),
    );
    await expectLater(
      api.getTask(999),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 404)),
    );
  });
}
