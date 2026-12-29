// Plik: packages/taskboard_server/lib/src/routes/project_routes.dart
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../auth/access.dart';
import '../data/repository.dart';
import '../http/authentication.dart';
import '../http/body.dart';
import '../http/errors.dart';
import '../http/json.dart';
import '../http/routing.dart';
import '../observability/audit.dart';

/// [onTaskDeleted] dostaje identyfikator każdego zadania usuniętego
/// razem z projektem.
void addProjectRoutes(
  Router api,
  TaskboardRepository repo, {
  Future<void> Function(int taskId)? onTaskDeleted,
}) {
  api
    ..methods('/projects', {
      'GET': (Request request) async {
        final projects = await repo.listProjects(request.requiredUser.userId);
        return jsonResponse([for (final p in projects) p.toJson()]);
      },
      'POST': (Request request) async {
        final input = await readBody(
          request,
          NewProject.fromJson,
          validate: validateNewProject,
        );
        final project = await repo.createProject(
          input,
          ownerId: request.requiredUser.userId,
        );
        return jsonResponse(
          project.toJson(),
          statusCode: 201,
          headers: {'location': '$apiPrefix/projects/${project.id}'},
        );
      },
    })
    ..methods('/projects/<id|[0-9]{1,18}>', {
      'GET': (Request request, String id) async {
        final project = await repo.getProject(
          int.parse(id),
          userId: request.requiredUser.userId,
        );
        if (project == null) throw NotFound('Nie ma projektu $id');
        return jsonResponse(project.toJson());
      },
      'DELETE': (Request request, String id) async {
        final projectId = int.parse(id);
        await requireProjectRole(
          repo,
          projectId,
          request.requiredUser,
          ProjectRole.owner,
        );
        final taskIds = await repo.deleteProject(projectId);
        if (taskIds == null) throw NotFound('Nie ma projektu $id');
        for (final taskId in taskIds) {
          await onTaskDeleted?.call(taskId);
        }
        request.audit('project.deleted', target: 'project:$projectId');
        return Response(204);
      },
    })
    ..methods('/projects/<id|[0-9]{1,18}>/members', {
      'GET': (Request request, String id) async {
        final projectId = int.parse(id);
        await requireProjectRole(
          repo,
          projectId,
          request.requiredUser,
          ProjectRole.viewer,
        );
        final members = await repo.listMembers(projectId);
        return jsonResponse([for (final m in members) m.toJson()]);
      },
      // Dodanie członka albo zmiana jego roli: tylko właściciel.
      'POST': (Request request, String id) async {
        final projectId = int.parse(id);
        await requireProjectRole(
          repo,
          projectId,
          request.requiredUser,
          ProjectRole.owner,
        );
        final body = await readBody(
          request,
          MemberRequest.fromJson,
          validate: (m) => [?validateEmail(m.email)],
        );
        final Member? member;
        try {
          member = await repo.setMember(projectId, body.email, body.role);
        } on LastOwner {
          throw const Conflict(
            'Projekt musi mieć co najmniej jednego właściciela',
            title: 'Konflikt',
          );
        }
        if (member == null) {
          throw ValidationFailed(const [
            FieldError('email', 'nie ma potwierdzonego konta z tym adresem'),
          ]);
        }
        request.audit(
          'member.set',
          target: 'project:$projectId',
          details: {'member': member.userId, 'role': member.role.name},
        );
        return jsonResponse(member.toJson());
      },
    })
    ..methods('/projects/<id|[0-9]{1,18}>/members/<userId|[0-9]{1,18}>', {
      // Właściciel usuwa dowolnego członka; każdy może odejść sam.
      'DELETE': (Request request, String id, String userId) async {
        final projectId = int.parse(id);
        final user = request.requiredUser;
        final leaving = int.parse(userId) == user.userId;
        await requireProjectRole(
          repo,
          projectId,
          user,
          leaving ? ProjectRole.viewer : ProjectRole.owner,
        );
        try {
          if (!await repo.removeMember(projectId, int.parse(userId))) {
            throw NotFound('Użytkownik $userId nie należy do projektu');
          }
        } on LastOwner {
          throw const Conflict(
            'Projekt musi mieć co najmniej jednego właściciela',
            title: 'Konflikt',
          );
        }
        request.audit(
          'member.removed',
          target: 'project:$projectId',
          details: {'member': int.parse(userId)},
        );
        return Response(204);
      },
    });
}
