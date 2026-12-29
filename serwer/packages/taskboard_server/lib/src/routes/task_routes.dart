// Plik: packages/taskboard_server/lib/src/routes/task_routes.dart
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../auth/access.dart';
import '../data/repository.dart';
import '../http/authentication.dart';
import '../http/body.dart';
import '../http/errors.dart';
import '../http/json.dart';
import '../http/pagination.dart';
import '../http/routing.dart';

/// [onTaskDeleted] pozwala posprzątać dane powiązane z zadaniem,
/// np. jego załączniki.
/// [onTaskChanged] dostaje każdą udaną zmianę (kanał na żywo, moduł 5.3)
/// razem z autorem zmiany (powiadomienia, moduł 6.4).
void addTaskRoutes(
  Router api,
  TaskboardRepository repo, {
  Future<void> Function(int taskId)? onTaskDeleted,
  Future<void> Function(
    int projectId,
    TaskChange change,
    int taskId,
    Task? task,
    int actorId,
  )?
  onTaskChanged,
}) {
  /// Identyfikator projektu, w którym użytkownik ma co najmniej [minimum].
  Future<int> project(Request request, String id, ProjectRole minimum) async {
    final projectId = int.parse(id);
    await requireProjectRole(repo, projectId, request.requiredUser, minimum);
    return projectId;
  }

  /// Identyfikator zadania z projektu, w którym użytkownik ma [minimum].
  Future<int> task(Request request, String id, ProjectRole minimum) async {
    final taskId = int.parse(id);
    await requireTaskRole(repo, taskId, request.requiredUser, minimum);
    return taskId;
  }

  api
    ..methods('/projects/<id|[0-9]{1,18}>/tasks', {
      'GET': (Request request, String id) async {
        final projectId = await project(request, id, ProjectRole.viewer);
        final query = request.url.queryParameters;
        final done = switch (query['done']) {
          null => null,
          'true' => true,
          'false' => false,
          final other => throw BadRequest(
            'done musi być true albo false, jest: $other',
          ),
        };
        final search = query['q'];
        if (search != null && search.length > 100) {
          throw const BadRequest('q może mieć najwyżej 100 znaków');
        }
        final cursor = query['cursor'];
        final afterId = decodeCursor(cursor);
        if (cursor != null && afterId == null) {
          throw const BadRequest('Niepoprawny kursor');
        }
        final limit = parseLimit(query['limit']);

        // Pobieramy o jeden więcej, żeby wiedzieć, czy jest następna strona.
        final tasks = await repo.listTasks(
          projectId,
          done: done,
          query: search,
          afterId: afterId,
          limit: limit + 1,
        );
        final page = Page(
          items: tasks.take(limit).toList(),
          nextCursor: tasks.length > limit
              ? encodeCursor(tasks[limit - 1].id)
              : null,
        );
        return jsonResponse(page.toJson((task) => task.toJson()));
      },
      'POST': (Request request, String id) async {
        final projectId = await project(request, id, ProjectRole.editor);
        final input = await readBody(
          request,
          NewTask.fromJson,
          validate: validateNewTask,
        );
        final task = await repo.createTask(projectId, input);
        await onTaskChanged?.call(
          projectId,
          TaskChange.created,
          task.id,
          task,
          request.requiredUser.userId,
        );
        return jsonResponse(
          task.toJson(),
          statusCode: 201,
          headers: {'location': '$apiPrefix/tasks/${task.id}'},
        );
      },
    })
    ..methods('/tasks/<id|[0-9]{1,18}>', {
      'GET': (Request request, String id) async {
        final found = await repo.getTask(
          await task(request, id, ProjectRole.viewer),
        );
        if (found == null) throw NotFound('Nie ma zadania $id');
        return jsonResponse(found.toJson());
      },
      'PATCH': (Request request, String id) async {
        final taskId = await task(request, id, ProjectRole.editor);
        final patch = await readBody(
          request,
          TaskPatch.fromJson,
          validate: validateTaskPatch,
        );
        try {
          final updated = await repo.updateTask(taskId, patch);
          if (updated == null) throw NotFound('Nie ma zadania $id');
          await onTaskChanged?.call(
            updated.projectId,
            TaskChange.updated,
            updated.id,
            updated,
            request.requiredUser.userId,
          );
          return jsonResponse(updated.toJson());
        } on VersionConflict catch (e) {
          throw Conflict(
            'Zadanie zmieniło się w międzyczasie: wysłano wersję '
            '${patch.version}, aktualna to ${e.current.version}',
          );
        }
      },
      'DELETE': (Request request, String id) async {
        final taskId = await task(request, id, ProjectRole.editor);
        final projectId = await repo.projectOfTask(taskId);
        if (!await repo.deleteTask(taskId)) {
          throw NotFound('Nie ma zadania $id');
        }
        await onTaskDeleted?.call(taskId);
        await onTaskChanged?.call(
          projectId!,
          TaskChange.deleted,
          taskId,
          null,
          request.requiredUser.userId,
        );
        return Response(204);
      },
    });
}
