// Plik: packages/taskboard_server/lib/src/auth/access.dart
import 'package:taskboard_shared/taskboard_shared.dart';

import '../data/repository.dart';
import '../http/errors.dart';
import 'sessions.dart';

/// Sprawdza, czy [user] ma w projekcie co najmniej rolę [minimum].
///
/// Kto do projektu nie należy, dostaje `404`, a nie `403`: odpowiedź
/// „nie wolno” zdradzałaby, że projekt o tym numerze istnieje.
/// Członek z za niską rolą dostaje `403`: wie o projekcie, więc nie ma
/// czego ukrywać, a komunikat mówi mu, czego brakuje.
Future<ProjectRole> requireProjectRole(
  TaskboardRepository repo,
  int projectId,
  AuthUser user,
  ProjectRole minimum,
) async {
  final role = await repo.roleFor(projectId, user.userId);
  if (role == null) throw NotFound('Nie ma projektu $projectId');
  if (!role.includes(minimum)) {
    throw Forbidden('Ta operacja wymaga roli „${minimum.name}”');
  }
  return role;
}

/// Jak [requireProjectRole], dla projektu, do którego należy zadanie.
Future<void> requireTaskRole(
  TaskboardRepository repo,
  int taskId,
  AuthUser user,
  ProjectRole minimum,
) async {
  final projectId = await repo.projectOfTask(taskId);
  if (projectId == null) throw NotFound('Nie ma zadania $taskId');
  try {
    await requireProjectRole(repo, projectId, user, minimum);
  } on NotFound {
    // Cudze zadanie wygląda dokładnie jak nieistniejące.
    throw NotFound('Nie ma zadania $taskId');
  }
}
