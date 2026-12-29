// Plik: packages/taskboard_shared/lib/src/client/project_replica.dart
import '../live/messages.dart';
import '../models/json.dart';
import '../models/task.dart';
import 'idempotency_key.dart';
import 'taskboard_api.dart';

/// Zmiana zrobiona lokalnie (offline), czekająca na wysłanie.
sealed class PendingChange {
  const PendingChange();

  Map<String, Object?> toJson();

  factory PendingChange.fromJson(Map<String, Object?> json) => switch (json) {
    {'op': 'create', 'localId': int id, 'task': Map<String, Object?> task} =>
      PendingCreate(
        id,
        NewTask.fromJson(task),
        // Zapis sprzed modułu 6.3 nie ma klucza: dostaje nowy.
        key: optionalField<String>(json, 'key') ?? newIdempotencyKey(),
      ),
    {
      'op': 'update',
      'taskId': int id,
      'patch': Map<String, Object?> patch,
      'base': Map<String, Object?> base,
    } =>
      PendingUpdate(id, TaskPatch.fromJson(patch), Task.fromJson(base)),
    {'op': 'delete', 'taskId': int id} => PendingDelete(id),
    _ => throw FormatException('Niepoprawna zmiana w kolejce', json),
  };
}

/// Nowe zadanie. Do czasu wysłania ma ujemny, lokalny identyfikator.
/// [key] to klucz idempotencji (moduł 6.3), zapisany razem ze zmianą:
/// każda próba wysłania, także po restarcie aplikacji, użyje tego samego.
final class PendingCreate extends PendingChange {
  final int localId;
  final NewTask task;
  final String key;
  PendingCreate(this.localId, this.task, {String? key})
    : key = key ?? newIdempotencyKey();

  @override
  Map<String, Object?> toJson() => {
    'op': 'create',
    'localId': localId,
    'task': task.toJson(),
    'key': key,
  };
}

/// Zmiana zadania. [base] to zadanie w wersji z serwera sprzed lokalnych
/// zmian: z niego wiadomo, które pola zmienił w międzyczasie ktoś inny.
final class PendingUpdate extends PendingChange {
  final int taskId;
  final TaskPatch patch;
  final Task base;
  const PendingUpdate(this.taskId, this.patch, this.base);

  @override
  Map<String, Object?> toJson() => {
    'op': 'update',
    'taskId': taskId,
    'patch': patch.toJson(),
    'base': base.toJson(),
  };
}

final class PendingDelete extends PendingChange {
  final int taskId;
  const PendingDelete(this.taskId);

  @override
  Map<String, Object?> toJson() => {'op': 'delete', 'taskId': taskId};
}

/// Lokalna kopia projektu: zadania, numer ostatniej znanej zmiany
/// i kolejka zmian zrobionych bez połączenia. Aplikacja pokazuje
/// [tasks] od razu, także offline; [synchronize] uzgadnia je z serwerem.
class ProjectReplica {
  final int projectId;

  /// Numer ostatniej zmiany z serwera; `null`: jeszcze nie pobrano stanu.
  int? lastSeq;
  final Map<int, Task> tasks;
  final List<PendingChange> pending;
  int _nextLocalId;

  /// Zmiana, która jest właśnie w drodze na serwer. Następnych zmian nie
  /// wolno z nią łączyć: serwer dostał ją już w dotychczasowym kształcie.
  PendingChange? _sending;

  /// Trwająca synchronizacja, wspólna dla równoczesnych wywołań.
  Future<SyncReport>? _syncing;

  ProjectReplica(this.projectId) : tasks = {}, pending = [], _nextLocalId = -1;

  // --- zmiany lokalne: od razu w [tasks] i w kolejce ---

  Task add(NewTask input) {
    final task = _draft(_nextLocalId--, input);
    tasks[task.id] = task;
    pending.add(PendingCreate(task.id, input));
    return task;
  }

  void update(int id, TaskPatch patch) {
    final current = tasks[id] ?? (throw ArgumentError.value(id, 'id'));
    tasks[id] = _patched(current, patch);
    // Kilka zmian tego samego zadania przed synchronizacją to jedna
    // zmiana z pierwotną bazą: konflikt liczymy względem stanu serwera.
    final i = pending.indexWhere(
      (p) => p is PendingUpdate && p.taskId == id && !identical(p, _sending),
    );
    if (i == -1) {
      pending.add(PendingUpdate(id, patch, current));
    } else {
      final earlier = pending[i] as PendingUpdate;
      pending[i] = PendingUpdate(
        id,
        TaskPatch(
          title: patch.title ?? earlier.patch.title,
          done: patch.done ?? earlier.patch.done,
          due: patch.due ?? earlier.patch.due,
        ),
        earlier.base,
      );
    }
  }

  void delete(int id) {
    if (tasks.remove(id) == null) throw ArgumentError.value(id, 'id');
    pending.removeWhere(
      (p) => p is PendingUpdate && p.taskId == id && !identical(p, _sending),
    );
    final waiting = pending.indexWhere(
      (p) => p is PendingCreate && p.localId == id && !identical(p, _sending),
    );
    if (waiting != -1) {
      // Zadanie nie dotarło na serwer: wystarczy zapomnieć o nim lokalnie.
      pending.removeAt(waiting);
    } else {
      // Dla zadania, które właśnie powstaje na serwerze, `id` jest jeszcze
      // lokalne; [_created] zamieni je na nadane.
      pending.add(PendingDelete(id));
    }
  }

  /// Zmiana z serwera. Zastosowana drugi raz daje ten sam wynik
  /// (idempotentna), więc powtórzone zdarzenie niczego nie psuje.
  void apply(TaskChanged change) {
    switch (change) {
      case TaskChanged(change: TaskChange.deleted, :final taskId):
        tasks.remove(taskId);
      case TaskChanged(:final task?):
        tasks[task.id] = task;
      case TaskChanged():
        break; // created/updated bez zadania: niepoprawne, pomijamy
    }
  }

  /// Serwer utworzył zadanie [localId] jako [created]: czekające zmiany
  /// tego zadania dostają nadany identyfikator.
  void _created(int localId, Task created) {
    tasks.remove(localId);
    for (final (i, change) in pending.indexed) {
      switch (change) {
        case PendingUpdate(:final taskId, :final patch) when taskId == localId:
          pending[i] = PendingUpdate(created.id, patch, created);
        case PendingDelete(:final taskId) when taskId == localId:
          pending[i] = PendingDelete(created.id);
        default:
          break;
      }
    }
    _settle(created);
  }

  /// Serwer odpowiedział stanem zadania [server]. Od niego liczymy teraz
  /// konflikty późniejszych zmian tego zadania, a w kopii pokazujemy go
  /// razem z nimi.
  void _settle(Task server) {
    tasks[server.id] = server;
    for (final (i, change) in pending.indexed) {
      if (change case PendingUpdate(:final taskId, :final patch)
          when taskId == server.id && !identical(change, _sending)) {
        pending[i] = PendingUpdate(taskId, patch, server);
      }
    }
    _reapply(server.id);
  }

  /// Nakłada na kopię zmiany, które czekają w kolejce: wszystkie albo
  /// tylko dotyczące zadania [id].
  void _reapply([int? id]) {
    for (final change in pending) {
      if (identical(change, _sending)) continue;
      switch (change) {
        case PendingCreate(:final localId, :final task):
          if (id == null) tasks[localId] = _draft(localId, task);
        case PendingUpdate(:final taskId, :final patch):
          if (id != null && id != taskId) continue;
          if (tasks[taskId] case final task?) {
            tasks[taskId] = _patched(task, patch);
          }
        case PendingDelete(:final taskId):
          if (id == null || id == taskId) tasks.remove(taskId);
      }
    }
  }

  /// Nowe zadanie, zanim serwer nada mu identyfikator i wersję.
  Task _draft(int localId, NewTask input) => Task(
    id: localId,
    projectId: projectId,
    title: input.title,
    done: false,
    due: input.due,
    version: 0,
    updatedAt: DateTime.now().toUtc(),
  );

  static Task _patched(Task task, TaskPatch patch) => Task(
    id: task.id,
    projectId: task.projectId,
    title: patch.title ?? task.title,
    done: patch.done ?? task.done,
    due: switch (patch.due) {
      null => task.due,
      (:final value) => value,
    },
    version: task.version,
    updatedAt: task.updatedAt,
  );

  // --- zapis na dysk (CLI) albo w lokalnej bazie (aplikacja) ---

  Map<String, Object?> toJson() => {
    'projectId': projectId,
    'lastSeq': lastSeq,
    'nextLocalId': _nextLocalId,
    'tasks': [for (final t in tasks.values) t.toJson()],
    'pending': [for (final p in pending) p.toJson()],
  };

  factory ProjectReplica.fromJson(Map<String, Object?> json) => switch (json) {
    {
      'projectId': int projectId,
      'lastSeq': final int? lastSeq,
      'nextLocalId': int nextLocalId,
      'tasks': List<Object?> tasks,
      'pending': List<Object?> pending,
    } =>
      ProjectReplica(projectId)
        ..lastSeq = lastSeq
        .._nextLocalId = nextLocalId
        ..tasks.addAll({
          for (final t in tasks)
            if (Task.fromJson(t as Map<String, Object?>) case final task)
              task.id: task,
        })
        ..pending.addAll([
          for (final p in pending)
            PendingChange.fromJson(p as Map<String, Object?>),
        ]),
    _ => throw FormatException('Niepoprawny zapis repliki', json),
  };
}

/// Co zrobiła synchronizacja.
final class SyncReport {
  var pushed = 0;
  var pulled = 0;
  var snapshot = false;

  /// Opisy sytuacji, o których warto powiedzieć użytkownikowi.
  final conflicts = <String>[];
}

/// Uzgadnia replikę z serwerem: najpierw wysyła kolejkę zmian, potem
/// pobiera zmiany innych. Błąd sieci przerywa synchronizację, ale nic
/// nie ginie: niewysłane zmiany zostają w kolejce na następny raz.
/// Gdy synchronizacja już trwa, zwraca jej wynik zamiast zaczynać drugą.
Future<SyncReport> synchronize(TaskboardApi api, ProjectReplica replica) =>
    replica._syncing ??= _synchronize(
      api,
      replica,
    ).whenComplete(() => replica._syncing = null);

Future<SyncReport> _synchronize(
  TaskboardApi api,
  ProjectReplica replica,
) async {
  final report = SyncReport();
  while (replica.pending.isNotEmpty) {
    final change = replica._sending = replica.pending.first;
    try {
      if (!await _push(api, replica, change, report)) {
        report.conflicts.add('Synchronizacja przerwana: spróbuj ponownie');
        return report;
      }
    } finally {
      replica._sending = null;
    }
    // Nie `removeAt(0)`: usuwamy dokładnie tę zmianę, którą wysłaliśmy.
    replica.pending.remove(change);
    report.pushed++;
  }
  await _pull(api, replica, report);
  return report;
}

/// Wysyła jedną zmianę. `false`: zostaje w kolejce na następny raz.
Future<bool> _push(
  TaskboardApi api,
  ProjectReplica replica,
  PendingChange change,
  SyncReport report,
) async {
  final tasks = replica.tasks;
  switch (change) {
    case PendingCreate(:final localId, :final task, :final key):
      final Task created;
      try {
        created = await api.createTask(
          replica.projectId,
          task,
          idempotencyKey: key,
        );
      } on ApiException catch (e) {
        // 404 dotyczyłoby całego projektu, a inne błędy mijają same:
        // zmiana zostaje w kolejce. Tych dwóch serwer nie przyjmie nigdy.
        if (e.status != 403 && e.status != 422) rethrow;
        tasks.remove(localId);
        replica.pending.removeWhere(
          (p) =>
              p is PendingUpdate && p.taskId == localId ||
              p is PendingDelete && p.taskId == localId,
        );
        report.conflicts.add(
          '„${task.title}”: serwer odrzucił nowe zadanie (${e.problem.title})',
        );
        return true;
      }
      replica._created(localId, created);
      return true;

    case PendingDelete(:final taskId):
      try {
        await api.deleteTask(taskId);
      } on ApiException catch (e) {
        switch (e.status) {
          case 404:
            break; // ktoś usunął je przed nami: cel osiągnięty
          case 403:
            replica._settle(await api.getTask(taskId)); // przywracamy
            report.conflicts.add(
              'Zadanie $taskId: brak uprawnień do usunięcia',
            );
          default:
            rethrow;
        }
      }
      return true;

    case PendingUpdate(:final taskId, :final patch, :final base):
      var version = base.version;
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          replica._settle(
            await api.updateTask(
              taskId,
              TaskPatch(
                title: patch.title,
                done: patch.done,
                due: patch.due,
                version: version,
              ),
            ),
          );
          return true;
        } on ApiException catch (e) {
          switch (e.status) {
            case 409:
              // Ktoś zmienił zadanie po nas. Pola, które zmieniliśmy, wygrywają;
              // resztę bierzemy z serwera. Konflikt zgłaszamy tylko, gdy
              // ktoś zmienił TO SAMO pole na inną wartość.
              final server = await api.getTask(taskId);
              final clashes = _clashes(patch, base, server);
              if (clashes.isNotEmpty) {
                report.conflicts.add(
                  'Zadanie $taskId: ${clashes.join(', ')} zmienione też przez '
                  'kogoś innego; zostaje twoja wersja',
                );
              }
              version = server.version;
            case 404:
              tasks.remove(taskId);
              report.conflicts.add(
                'Zadanie $taskId usunięto na serwerze; twoja zmiana przepadła',
              );
              return true;
            case 403 || 422:
              replica._settle(await api.getTask(taskId)); // wersja serwera
              report.conflicts.add(
                'Zadanie $taskId: serwer odrzucił zmianę (${e.problem.title})',
              );
              return true;
            default:
              rethrow;
          }
        }
      }
      return false; // trzy konflikty z rzędu: spróbujemy przy następnej
  }
}

List<String> _clashes(TaskPatch ours, Task base, Task server) => [
  if (ours.title case final title?
      when server.title != base.title && server.title != title)
    'title',
  if (ours.done case final done?
      when server.done != base.done && server.done != done)
    'done',
  if (ours.due case (:final value)
      when server.due != base.due && server.due != value)
    'due',
];

Future<void> _pull(
  TaskboardApi api,
  ProjectReplica replica,
  SyncReport report,
) async {
  while (true) {
    final response = await api.getChanges(
      replica.projectId,
      since: replica.lastSeq,
    );
    if (response.snapshot case final tasks?) {
      replica.tasks
        ..clear()
        ..addAll({for (final t in tasks) t.id: t});
      report.snapshot = true;
    } else if (response.changes.any((c) => c is! TaskChanged)) {
      // Zmiana, której ta wersja nie rozumie (nowszy serwer, moduł 6.1):
      // pominięcie jej rozjechałoby kopię, więc pobieramy pełny stan.
      replica.lastSeq = null;
      continue;
    } else {
      response.changes.cast<TaskChanged>().forEach(replica.apply);
      report.pulled += response.changes.length;
    }
    // Zmiany zrobione w trakcie pobierania: wersja z serwera ich nie ma.
    replica._reapply();
    replica.lastSeq = response.lastSeq;
    if (!response.hasMore) return;
  }
}
