// Plik: packages/taskboard_server/test/openapi_test.dart
import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:taskboard_server/src/http/routing.dart';
import 'package:taskboard_server/src/openapi.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  final spec = openApiSpec();
  final paths = spec['paths'] as Map<String, Object?>;
  final schemas =
      (spec['components'] as Map)['schemas'] as Map<String, Object?>;

  Set<String> propertiesOf(String schema) =>
      ((schemas[schema] as Map)['properties'] as Map).keys.toSet().cast();

  group('każda operacja ze specyfikacji istnieje w routerze', () {
    late Handler handler;
    setUpAll(() async => handler = await loggedInHandler());
    for (final MapEntry(key: path, value: item) in paths.entries) {
      for (final method in (item as Map).keys.where((k) => k != 'parameters')) {
        test('${method.toUpperCase()} $path', () async {
          final response = await handler(
            Request(
              method.toUpperCase(),
              Uri.parse(
                'http://localhost${path.replaceAll(RegExp(r'\{\w+\}'), '1')}',
              ),
            ),
          );
          final body = await response.readAsString();
          // Trasa istnieje, jeśli nie dostaliśmy 405 ani 404 „nie ma
          // takiego zasobu API” (404 „nie ma projektu 1” jest w porządku).
          expect(response.statusCode, isNot(405));
          expect(body, isNot(contains('Nie ma takiego zasobu API')));
        });
      }
    }
  });

  test('każda trasa routera jest w specyfikacji', () {
    testHandler(); // buduje router, a `methods` zapisuje trasy w rejestrze
    final documented = {
      for (final MapEntry(key: path, value: item) in paths.entries)
        for (final method in (item as Map).keys.where((k) => k != 'parameters'))
          '${method.toUpperCase()} $path',
    };
    // '/projects/<id|[0-9]{1,18}>/tasks' → '/api/projects/{id}/tasks'
    final undocumented = [
      for (final (method, route) in registeredRoutes)
        if ('$method $apiPrefix${route.replaceAllMapped(RegExp(r'<(\w+)(\|[^>]*)?>'), (m) => '{${m[1]}}')}'
            case final operation when !documented.contains(operation))
          operation,
    ];
    expect(registeredRoutes, isNotEmpty);
    expect(undocumented, isEmpty);
  });

  test('schematy mają dokładnie pola z toJson()', () {
    final task = Task(
      id: 1,
      projectId: 1,
      title: 't',
      done: false,
      due: DateTime.utc(2026),
      version: 1,
      updatedAt: DateTime.utc(2026),
    );
    final project = Project(
      id: 1,
      name: 'p',
      createdAt: DateTime.utc(2026),
      role: ProjectRole.owner,
    );
    const problem = Problem(
      title: 't',
      status: 422,
      detail: 'd',
      errors: [FieldError('f', 'm')],
      requestId: 'r',
    );
    expect(propertiesOf('Task'), task.toJson().keys.toSet());
    expect(propertiesOf('Project'), project.toJson().keys.toSet());
    expect(propertiesOf('Problem'), problem.toJson().keys.toSet());
    expect(
      propertiesOf('Member'),
      const Member(
        userId: 1,
        email: 'e',
        role: ProjectRole.viewer,
      ).toJson().keys.toSet(),
    );
    expect(
      propertiesOf('TokenPair'),
      const TokenPair(
        accessToken: 'a',
        refreshToken: 'r',
        expiresIn: 1,
      ).toJson().keys.toSet(),
    );
    expect(
      propertiesOf('SessionInfo'),
      SessionInfo(
        id: 1,
        device: 'd',
        createdAt: DateTime.utc(2026),
        lastUsedAt: DateTime.utc(2026),
        current: true,
      ).toJson().keys.toSet(),
    );
    expect(
      propertiesOf('LoginRequest'),
      const LoginRequest(Credentials(email: 'e', password: 'p'))
          .toJson()
          .keys
          .toSet(),
    );
    expect(
      propertiesOf('NewTask'),
      NewTask(title: 't', due: DateTime.utc(2026)).toJson().keys.toSet(),
    );
    expect(
      propertiesOf('Attachment'),
      const Attachment(
        name: 'a.png',
        size: 1,
        contentType: 'image/png',
        hasThumbnail: true,
      ).toJson().keys.toSet(),
    );
    final device = Device(
      id: 1,
      kind: DeviceKind.webhook,
      address: 'https://example.com',
      createdAt: DateTime.utc(2026),
    );
    expect(propertiesOf('Device'), device.toJson().keys.toSet());
    expect(
      propertiesOf('DeviceRegistration'),
      DeviceRegistration(device, 's').toJson().keys.toSet(),
    );
    expect(
      propertiesOf('TokenConfirmation'),
      const TokenConfirmation('t', password: 'p').toJson().keys.toSet(),
    );
    expect(
      propertiesOf('TaskPatch'),
      const TaskPatch(
        title: 't',
        done: true,
        due: (value: null),
        version: 1,
      ).toJson().keys.toSet(),
    );
  });

  test('specyfikacja jest dostępna pod /api/openapi.json', () async {
    final handler = testHandler();
    final response = await handler(
      Request('GET', Uri.parse('http://localhost/api/openapi.json')),
    );
    expect(response.statusCode, 200);
    final json = jsonDecode(await response.readAsString()) as Map;
    expect(json['openapi'], '3.1.0');
  });
}
