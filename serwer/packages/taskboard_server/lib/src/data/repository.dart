// Plik: packages/taskboard_server/lib/src/data/repository.dart
import 'package:taskboard_shared/taskboard_shared.dart';

/// Dostęp do danych tablicy zadań. Handlery znają tylko ten interfejs,
/// więc magazyn danych (pamięć, SQLite) można podmienić bez ich zmiany.
abstract interface class TaskboardRepository {
  /// Projekty, do których należy użytkownik, z jego rolą.
  Future<List<Project>> listProjects(int userId);

  /// Projekt z rolą użytkownika albo `null`, gdy projektu nie ma
  /// LUB użytkownik do niego nie należy.
  Future<Project?> getProject(int id, {required int userId});

  /// Nowy projekt; [ownerId] zostaje jego właścicielem.
  Future<Project> createProject(NewProject input, {required int ownerId});

  /// Usuwa projekt razem z zadaniami i zwraca identyfikatory usuniętych
  /// zadań (np. do posprzątania załączników) albo `null`, gdy projektu
  /// nie było.
  Future<List<int>?> deleteProject(int id);

  /// Rola użytkownika w projekcie albo `null`, gdy do niego nie należy.
  Future<ProjectRole?> roleFor(int projectId, int userId);

  /// Projekt, do którego należy zadanie, albo `null`, gdy zadania nie ma.
  Future<int?> projectOfTask(int taskId);

  Future<List<Member>> listMembers(int projectId);

  /// Dodaje użytkownika o adresie [email] albo zmienia jego rolę.
  /// `null`, gdy nie ma konta z tym adresem. Odebranie roli ostatniemu
  /// właścicielowi rzuca [LastOwner].
  Future<Member?> setMember(int projectId, String email, ProjectRole role);

  /// Usuwa członka; `false`, gdy nie należał. Ostatni właściciel: [LastOwner].
  Future<bool> removeMember(int projectId, int userId);

  /// Zadania projektu o id większym niż [afterId], rosnąco po id.
  /// [query] to słowa do wyszukania w tytule (każde jako początek słowa).
  Future<List<Task>> listTasks(
    int projectId, {
    bool? done,
    String? query,
    int? afterId,
    required int limit,
  });
  Future<Task?> getTask(int id);
  Future<Task> createTask(int projectId, NewTask input);

  /// Zwraca `null`, gdy zadania nie ma. Gdy [TaskPatch.version] jest
  /// podane i różni się od wersji zadania, rzuca [VersionConflict].
  Future<Task?> updateTask(int id, TaskPatch patch);
  Future<bool> deleteTask(int id);
}

/// Zmiana oparta na nieaktualnej wersji zasobu.
final class VersionConflict implements Exception {
  final Task current;

  const VersionConflict(this.current);
}

/// Operacja zostawiłaby projekt bez właściciela.
final class LastOwner implements Exception {
  const LastOwner();
}
