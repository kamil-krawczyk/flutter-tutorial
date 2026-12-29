// Plik: packages/taskboard_server/lib/src/routes/sync_routes.dart
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../auth/access.dart';
import '../data/repository.dart';
import '../http/authentication.dart';
import '../http/errors.dart';
import '../http/json.dart';
import '../http/routing.dart';
import '../live/event_log.dart';

/// `GET /projects/{id}/changes?since=N`: synchronizacja przyrostowa.
///
/// Z `since` zwraca zmiany z dziennika (najwyżej [maxChanges], dalej
/// `hasMore`). Bez `since` albo gdy dziennik po `since` jest niekompletny,
/// zwraca pełny stan projektu (`snapshot`).
void addSyncRoutes(
  Router api,
  TaskboardRepository repo,
  EventLog events, {
  int maxChanges = 500,
}) {
  api.methods('/projects/<id|[0-9]{1,18}>/changes', {
    'GET': (Request request, String id) async {
      final projectId = int.parse(id);
      await requireProjectRole(
        repo,
        projectId,
        request.requiredUser,
        ProjectRole.viewer,
      );
      final since = switch (request.url.queryParameters['since']) {
        null => null,
        final raw =>
          int.tryParse(raw) ??
              (throw const BadRequest('since: oczekiwano liczby')),
      };

      if (since == null || !events.isComplete(since)) {
        // Numer czytamy PRZED zadaniami. Zmiana, która wejdzie pomiędzy,
        // będzie już w zadaniach, a przy następnej synchronizacji przyjdzie
        // jeszcze raz jako zdarzenie. Zastosowanie jej drugi raz niczego
        // nie psuje. W odwrotnej kolejności zmiana mogłaby przepaść.
        final lastSeq = events.lastSeq(projectId);
        return jsonResponse(
          ProjectChanges(
            lastSeq: lastSeq,
            snapshot: await _allTasks(repo, projectId),
          ).toJson(),
        );
      }

      final changes = events.since(projectId, since, limit: maxChanges + 1);
      final page = changes.take(maxChanges).toList();
      return jsonResponse(
        ProjectChanges(
          lastSeq: page.isEmpty ? since : page.last.seq,
          changes: page,
          hasMore: changes.length > maxChanges,
        ).toJson(),
      );
    },
  });
}

Future<List<Task>> _allTasks(TaskboardRepository repo, int projectId) async {
  final all = <Task>[];
  while (true) {
    final page = await repo.listTasks(
      projectId,
      afterId: all.lastOrNull?.id,
      limit: 500,
    );
    all.addAll(page);
    if (page.length < 500) return all;
  }
}
