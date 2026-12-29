// Plik: packages/taskboard_server/lib/src/app.dart
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_static/shelf_static.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import 'auth/accounts.dart';
import 'auth/oidc.dart';
import 'auth/sessions.dart';
import 'data/repository.dart';
import 'files/attachment_store.dart';
import 'http/app_version.dart';
import 'http/authentication.dart';
import 'http/cors.dart';
import 'http/errors.dart';
import 'http/etag.dart';
import 'http/forwarded.dart';
import 'http/idempotency.dart';
import 'http/json.dart';
import 'http/limits.dart';
import 'http/middleware.dart';
import 'http/rate_limit.dart';
import 'http/routing.dart';
import 'http/security_headers.dart';
import 'live/hub.dart';
import 'live/live_handler.dart';
import 'live/sse_routes.dart';
import 'notify/devices.dart';
import 'notify/outbox.dart';
import 'observability/audit.dart';
import 'observability/health.dart';
import 'observability/logger.dart';
import 'observability/request_log.dart';
import 'openapi.dart';
import 'routes/attachment_routes.dart';
import 'routes/device_routes.dart';
import 'routes/auth_routes.dart';
import 'routes/project_routes.dart';
import 'routes/session_routes.dart';
import 'routes/sync_routes.dart';
import 'routes/task_routes.dart';

/// Buduje kompletny handler aplikacji: routing + middleware.
///
/// Gdy podano [publicDir], pliki z tego katalogu są serwowane pod `/`.
Handler buildHandler({
  required TaskboardRepository repository,
  required AttachmentStore attachments,
  required AccountService accounts,
  required SessionService sessions,
  required LiveHub live,
  OidcVerifier? oidc,
  String? publicDir,
  int maxBodyBytes = 10 * 1024 * 1024,
  bool tls = false,
  Set<String> corsOrigins = const {},
  TokenBuckets? rateLimiter,
  AppVersion? minAppVersion,
  Database? idempotencyDb,
  DeviceStore? devices,
  NotificationOutbox? notifications,
  bool allowLocalhostWebhooks = false,
  Logger? logger,
  AuditLog? audit,
  Readiness? readiness,
  Set<String> trustedProxies = const {},
}) {
  // Trasy chronione: wszystko, czego nie ma na liście publicznej.
  final protected = Router(notFoundHandler: _apiNotFound);
  addProjectRoutes(protected, repository, onTaskDeleted: attachments.deleteAll);
  addTaskRoutes(
    protected,
    repository,
    onTaskDeleted: attachments.deleteAll,
    onTaskChanged: (projectId, change, taskId, task, actorId) async {
      await live.publish(projectId, change, taskId, task: task);
      if (notifications != null) {
        // Powiadamiamy pozostałych członków projektu, nie autora zmiany.
        final members = await repository.listMembers(projectId);
        notifications.enqueue(
          [
            for (final m in members)
              if (m.userId != actorId) m.userId,
          ],
          {
            'event': 'task.${change.name}',
            'projectId': projectId,
            'taskId': taskId,
            'title': ?task?.title,
            'actorId': actorId,
          },
        );
      }
    },
  );
  if (devices != null) {
    addDeviceRoutes(
      protected,
      devices,
      allowLocalhostWebhooks: allowLocalhostWebhooks,
    );
  }
  addAttachmentRoutes(protected, repository, attachments);
  addSseRoutes(protected, repository, live);
  addSyncRoutes(protected, repository, live.events);
  addSessionRoutes(
    protected,
    sessions,
    onSessionsRevoked: (userId, sessionId) => sessionId == null
        ? live.closeUser(userId)
        : live.closeSession(sessionId),
  );

  // Trasy publiczne, a pod nimi (mount '/') chronione za requireUser.
  final api = Router()
    ..methods('/info', {
      'GET': (Request request) => jsonResponse({
        'apiVersion': apiVersion,
        'serverTime': DateTime.now().toUtc().toIso8601String(),
        'minAppVersion': ?minAppVersion?.toString(),
      }),
    })
    ..methods('/live', {'GET': liveHandler(live, allowedOrigins: corsOrigins)})
    ..methods('/openapi.json', {
      'GET': (Request request) => jsonResponse(openApiSpec()),
    });
  if (audit != null) addAuditRoutes(protected, audit);
  addAuthRoutes(api, accounts);
  addLoginRoutes(api, accounts, sessions, oidc: oidc);
  var protectedPipeline = const Pipeline().addMiddleware(requireUser());
  if (idempotencyDb != null) {
    protectedPipeline = protectedPipeline.addMiddleware(
      idempotency(idempotencyDb),
    );
  }
  api.mount('/', protectedPipeline.addHandler(protected.call));

  final root = publicDir == null
      ? Router()
      : Router(
          notFoundHandler: createStaticHandler(
            publicDir,
            defaultDocument: 'index.html',
          ),
        );
  if (readiness != null) root.get('/ready', readiness.handler);
  root
    ..get(healthPath, _health)
    ..mount('$apiPrefix/', api.call);

  var pipeline = const Pipeline();
  // Najpierw adres klienta: korzystają z niego log, limity i audyt.
  if (trustedProxies.isNotEmpty) {
    pipeline = pipeline.addMiddleware(forwardedFor(trustedProxies));
  }
  if (tls) pipeline = pipeline.addMiddleware(hsts());
  pipeline = pipeline.addMiddleware(requestId());
  // Bez loggera: zwykły logRequests z shelf, jak przed modułem 8.1.
  pipeline = pipeline.addMiddleware(
    logger == null ? logRequests() : requestLog(logger),
  );
  pipeline = pipeline
      // Na zewnątrz obsługi błędów: nagłówki trafiają też do odpowiedzi
      // 4xx/5xx. Bez CORS na błędach aplikacja webowa nie odczyta ich treści.
      .addMiddleware(securityHeaders())
      .addMiddleware(cors(corsOrigins))
      .addMiddleware(errorHandling(log: logger));
  if (minAppVersion != null) {
    pipeline = pipeline.addMiddleware(requireAppVersion(minAppVersion));
  }
  if (rateLimiter != null) {
    pipeline = pipeline.addMiddleware(
      rateLimit(rateLimiter, (request) => request.clientAddress),
    );
  }
  pipeline = pipeline
      .addMiddleware(limitBody(maxBodyBytes))
      .addMiddleware(serverTiming())
      .addMiddleware(conditionalGet())
      .addMiddleware(authentication(sessions));
  if (audit != null) pipeline = pipeline.addMiddleware(auditing(audit));
  return pipeline.addHandler(root.call);
}

Response _health(Request request) {
  return jsonResponse({'status': 'ok', 'apiVersion': apiVersion});
}

Response _apiNotFound(Request request) =>
    throw NotFound('Nie ma takiego zasobu API: ${request.requestedUri.path}');
