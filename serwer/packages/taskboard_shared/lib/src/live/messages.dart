// Plik: packages/taskboard_shared/lib/src/live/messages.dart
import '../models/json.dart';
import '../models/task.dart';

/// Wersja protokołu kanału na żywo. Rośnie przy zmianach niezgodnych
/// wstecz; dodanie nowej wiadomości jej nie zmienia (sekcja 3 modułu 5.2).
const liveProtocolVersion = 1;

// ─── klient → serwer ────────────────────────────────────────────────────

/// Wiadomość od klienta. Każda ma pole `type`.
sealed class ClientMessage {
  const ClientMessage();

  Map<String, Object?> toJson();

  /// Odczytuje wiadomość; [FormatException] dla nieznanego typu albo
  /// złego kształtu (serwer odpowiada wtedy błędem).
  static ClientMessage fromJson(Object? json) => switch (json) {
    {'type': 'authenticate', 'accessToken': final String token} => Authenticate(
      token,
      appVersion: optionalField<String>(json, 'appVersion'),
    ),
    {'type': 'subscribe', 'projectId': final int projectId} => Subscribe(
      projectId,
      since: optionalField<int>(json, 'since'),
    ),
    {'type': 'unsubscribe', 'projectId': final int projectId} => Unsubscribe(
      projectId,
    ),
    {'type': 'ping', 'id': final int id} => Ping(id),
    _ => throw FormatException('Nieznana wiadomość', json),
  };
}

/// Pierwsza wiadomość po połączeniu: token dostępu (moduł 5.3).
final class Authenticate extends ClientMessage {
  final String accessToken;

  /// Wersja aplikacji (moduł 6.1). Pole opcjonalne: starsze klienty go
  /// nie wysyłają, więc zmiana jest zgodna wstecz.
  final String? appVersion;
  const Authenticate(this.accessToken, {this.appVersion});

  @override
  Map<String, Object?> toJson() => {
    'type': 'authenticate',
    'accessToken': accessToken,
    'appVersion': ?appVersion,
  };
}

/// Prośba o zdarzenia projektu; [since] to numer ostatniego znanego
/// zdarzenia (moduł 5.4).
final class Subscribe extends ClientMessage {
  final int projectId;
  final int? since;
  const Subscribe(this.projectId, {this.since});

  @override
  Map<String, Object?> toJson() => {
    'type': 'subscribe',
    'projectId': projectId,
    'since': ?since,
  };
}

final class Unsubscribe extends ClientMessage {
  final int projectId;
  const Unsubscribe(this.projectId);

  @override
  Map<String, Object?> toJson() => {
    'type': 'unsubscribe',
    'projectId': projectId,
  };
}

final class Ping extends ClientMessage {
  final int id;
  const Ping(this.id);

  @override
  Map<String, Object?> toJson() => {'type': 'ping', 'id': id};
}

// ─── serwer → klient ────────────────────────────────────────────────────

/// Wiadomość od serwera.
sealed class ServerMessage {
  const ServerMessage();

  Map<String, Object?> toJson();

  /// Odczytuje wiadomość. Nieznany typ to [UnknownServerMessage], a nie
  /// błąd: starsza aplikacja musi przeżyć nowe wiadomości serwera.
  static ServerMessage fromJson(Object? json) => switch (json) {
    {'type': 'welcome', 'protocolVersion': final int version} => Welcome(
      version,
    ),
    {'type': 'authenticated', 'userId': final int userId} => Authenticated(
      userId,
    ),
    {
      'type': 'subscribed',
      'projectId': final int id,
      'lastSeq': final int seq,
    } =>
      Subscribed(id, lastSeq: seq),
    {'type': 'pong', 'id': final int id} => Pong(id),
    {
      'type': 'taskChanged',
      'seq': final int seq,
      'projectId': final int projectId,
      'change': final String change,
      'taskId': final int taskId,
    }
        // Wartość, której ta wersja nie zna (np. dodana na serwerze później):
        // `byName` rzuciłby ArgumentError, więc wiadomość trafia niżej,
        // do UnknownServerMessage.
        when _changes.containsKey(change) =>
      TaskChanged(
        seq: seq,
        projectId: projectId,
        change: _changes[change]!,
        taskId: taskId,
        task: switch (json['task']) {
          final Map<String, Object?> task => Task.fromJson(task),
          _ => null,
        },
      ),
    {'type': 'resyncRequired', 'projectId': final int projectId} =>
      ResyncRequired(projectId),
    {'type': 'error', 'code': final String code, 'message': final String m} =>
      LiveError(code, m),
    {'type': final String type} => UnknownServerMessage(type),
    _ => throw FormatException('Niepoprawna wiadomość serwera', json),
  };
}

final class Welcome extends ServerMessage {
  final int protocolVersion;
  const Welcome(this.protocolVersion);

  @override
  Map<String, Object?> toJson() => {
    'type': 'welcome',
    'protocolVersion': protocolVersion,
  };
}

final class Authenticated extends ServerMessage {
  final int userId;
  const Authenticated(this.userId);

  @override
  Map<String, Object?> toJson() => {'type': 'authenticated', 'userId': userId};
}

/// Potwierdzenie subskrypcji z numerem ostatniego zdarzenia projektu.
final class Subscribed extends ServerMessage {
  final int projectId;
  final int lastSeq;
  const Subscribed(this.projectId, {required this.lastSeq});

  @override
  Map<String, Object?> toJson() => {
    'type': 'subscribed',
    'projectId': projectId,
    'lastSeq': lastSeq,
  };
}

final class Pong extends ServerMessage {
  final int id;
  const Pong(this.id);

  @override
  Map<String, Object?> toJson() => {'type': 'pong', 'id': id};
}

enum TaskChange { created, updated, deleted }

final _changes = TaskChange.values.asNameMap();

/// Zmiana zadania. [seq] rośnie w obrębie całego serwera; [task] jest
/// `null` dla usuniętego zadania.
final class TaskChanged extends ServerMessage {
  final int seq;
  final int projectId;
  final TaskChange change;
  final int taskId;
  final Task? task;

  const TaskChanged({
    required this.seq,
    required this.projectId,
    required this.change,
    required this.taskId,
    this.task,
  });

  @override
  Map<String, Object?> toJson() => {
    'type': 'taskChanged',
    'seq': seq,
    'projectId': projectId,
    'change': change.name,
    'taskId': taskId,
    'task': task?.toJson(),
  };
}

/// Klient był offline zbyt długo: brakujących zdarzeń już nie ma, trzeba
/// pobrać stan projektu przez REST (moduł 5.4).
final class ResyncRequired extends ServerMessage {
  final int projectId;
  const ResyncRequired(this.projectId);

  @override
  Map<String, Object?> toJson() => {
    'type': 'resyncRequired',
    'projectId': projectId,
  };
}

final class LiveError extends ServerMessage {
  final String code;
  final String message;
  const LiveError(this.code, this.message);

  @override
  Map<String, Object?> toJson() => {
    'type': 'error',
    'code': code,
    'message': message,
  };
}

/// Wiadomość nowszego serwera, której ta wersja klienta nie zna.
final class UnknownServerMessage extends ServerMessage {
  final String type;
  const UnknownServerMessage(this.type);

  @override
  Map<String, Object?> toJson() => {'type': type};
}
