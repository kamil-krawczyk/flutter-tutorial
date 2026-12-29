// Plik: packages/taskboard_shared/test/messages_test.dart
import 'dart:convert';

import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

/// JSON w obie strony, przez prawdziwe kodowanie.
Object? roundTrip(Map<String, Object?> json) => jsonDecode(jsonEncode(json));

void main() {
  final task = Task(
    id: 3,
    projectId: 1,
    title: 'Mleko',
    done: false,
    due: null,
    version: 2,
    updatedAt: DateTime.utc(2026, 12, 3),
  );

  test('wiadomości klienta w obie strony', () {
    for (final message in <ClientMessage>[
      const Authenticate('token'),
      const Subscribe(1, since: 41),
      const Subscribe(2),
      const Unsubscribe(1),
      const Ping(7),
    ]) {
      final copy = ClientMessage.fromJson(roundTrip(message.toJson()));
      expect(copy.toJson(), message.toJson());
    }
  });

  test('wiadomości serwera w obie strony', () {
    for (final message in <ServerMessage>[
      const Welcome(1),
      const Authenticated(5),
      const Subscribed(1, lastSeq: 42),
      const Pong(7),
      TaskChanged(
        seq: 42,
        projectId: 1,
        change: TaskChange.updated,
        taskId: 3,
        task: task,
      ),
      const TaskChanged(
        seq: 43,
        projectId: 1,
        change: TaskChange.deleted,
        taskId: 3,
      ),
      const ResyncRequired(1),
      const LiveError('bad_message', 'Nieznana wiadomość'),
    ]) {
      final copy = ServerMessage.fromJson(roundTrip(message.toJson()));
      expect(copy.toJson(), message.toJson());
    }
  });

  test('nieznana wiadomość serwera nie jest błędem', () {
    final message = ServerMessage.fromJson({'type': 'commentAdded', 'id': 1});
    expect(message, isA<UnknownServerMessage>());
  });

  test('nieznana wartość enuma (nowszy serwer) nie jest błędem', () {
    final message = ServerMessage.fromJson({
      'type': 'taskChanged',
      'seq': 7,
      'projectId': 1,
      'change': 'moved', // wartość dodana w przyszłej wersji serwera
      'taskId': 3,
    });
    expect(message, isA<UnknownServerMessage>());
  });

  test('nieznana wiadomość klienta to FormatException', () {
    expect(
      () => ClientMessage.fromJson({'type': 'teleport'}),
      throwsFormatException,
    );
  });
}
