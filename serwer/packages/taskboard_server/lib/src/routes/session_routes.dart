// Plik: packages/taskboard_server/lib/src/routes/session_routes.dart
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../auth/accounts.dart';
import '../auth/oidc.dart';
import '../auth/sessions.dart';
import '../http/authentication.dart';
import '../http/body.dart';
import '../http/errors.dart';
import '../http/json.dart';
import '../http/routing.dart';
import '../observability/audit.dart';

/// Publiczne: logowanie (hasłem albo ID tokenem dostawcy) i odświeżanie.
void addLoginRoutes(
  Router api,
  AccountService accounts,
  SessionService sessions, {
  OidcVerifier? oidc,
}) {
  if (oidc != null) {
    api.methods('/auth/oidc', {
      'POST': (Request request) async {
        final body = await readBody(
          request,
          OidcLoginRequest.fromJson,
          validate: (b) => [?validateDevice(b.device)],
        );
        final identity = await oidc.verify(body.idToken);
        if (identity == null) {
          throw const Unauthorized('Nieprawidłowy token dostawcy tożsamości');
        }
        final user = accounts.loginWithIdentity(identity);
        if (user == null) {
          throw const Unauthorized('Dostawca nie potwierdził adresu e-mail');
        }
        request.auditAs(
          user.id,
          'login.oidc',
          details: {'device': body.device},
        );
        return jsonResponse(sessions.start(user.id, body.device).toJson());
      },
    });
  }
  api
    ..methods('/auth/login', {
      'POST': (Request request) async {
        final login = await readBody(
          request,
          LoginRequest.fromJson,
          validate: (l) => l.validate(),
        );
        final result = await accounts.authenticate(
          login.credentials,
          clientKey: request.clientAddress,
        );
        // Nieudane próby zapisujemy z adresem e-mail, na który próbowano
        // się zalogować: seria prób na jedno konto to sygnał ataku.
        final email = normalizeEmail(login.credentials.email);
        switch (result) {
          case LoginSucceeded(:final user):
            request.auditAs(
              user.id,
              'login.succeeded',
              details: {'device': login.device},
            );
            return jsonResponse(sessions.start(user.id, login.device).toJson());
          case LoginFailed(:final accountId):
            // Właściciel konta zobaczy próbę w swojej aktywności.
            request.auditAs(
              accountId,
              'login.failed',
              details: {'email': email},
            );
            // Ten sam komunikat dla złego adresu i złego hasła (moduł 4.2).
            throw const Unauthorized('Zły e-mail lub hasło');
          case LoginThrottled(:final retryAfter):
            request.auditAs(null, 'login.throttled', details: {'email': email});
            throw TooManyRequests(
              'Za dużo nieudanych prób logowania',
              retryAfter: retryAfter,
            );
        }
      },
    })
    ..methods('/auth/refresh', {
      'POST': (Request request) async {
        final body = await readBody(request, RefreshRequest.fromJson);
        final tokens = sessions.refresh(body.refreshToken);
        if (tokens == null) {
          throw const Unauthorized('Sesja wygasła, zaloguj się ponownie');
        }
        return jsonResponse(tokens.toJson());
      },
    });
}

/// Chronione: zarządzanie własnymi sesjami. [onSessionsRevoked] dostaje
/// użytkownika i sesję (`null` = wszystkie jego sesje), np. żeby zamknąć
/// ich połączenia na żywo.
void addSessionRoutes(
  Router api,
  SessionService sessions, {
  void Function(int userId, int? sessionId)? onSessionsRevoked,
}) {
  api
    ..methods('/auth/logout', {
      'POST': (Request request) {
        final user = request.requiredUser;
        sessions.revoke(user.userId, user.sessionId);
        onSessionsRevoked?.call(user.userId, user.sessionId);
        request.audit('logout', target: 'session:${user.sessionId}');
        return Response(204);
      },
    })
    ..methods('/auth/logout-all', {
      'POST': (Request request) {
        final userId = request.requiredUser.userId;
        sessions.revokeAll(userId);
        onSessionsRevoked?.call(userId, null);
        request.audit('logout.all');
        return Response(204);
      },
    })
    ..methods('/auth/sessions', {
      'GET': (Request request) {
        final user = request.requiredUser;
        return jsonResponse([
          for (final s in sessions.list(
            user.userId,
            currentSessionId: user.sessionId,
          ))
            s.toJson(),
        ]);
      },
    })
    ..methods('/auth/sessions/<id|[0-9]{1,18}>', {
      'DELETE': (Request request, String id) {
        final userId = request.requiredUser.userId;
        if (!sessions.revoke(userId, int.parse(id))) {
          throw NotFound('Nie ma sesji $id');
        }
        onSessionsRevoked?.call(userId, int.parse(id));
        request.audit('session.revoked', target: 'session:$id');
        return Response(204);
      },
    });
}
