// Plik: packages/taskboard_server/lib/src/routes/auth_routes.dart
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../auth/accounts.dart';
import '../http/body.dart';
import '../http/errors.dart';
import '../http/json.dart';
import '../http/routing.dart';

const _invalidToken = BadRequest('Link jest nieprawidłowy albo wygasł');

void addAuthRoutes(Router api, AccountService accounts) {
  api
    ..methods('/auth/register', {
      'POST': (Request request) async {
        final credentials = await readBody(
          request,
          Credentials.fromJson,
          validate: (c) => c.validate(),
        );
        await accounts.register(credentials);
        // Ta sama odpowiedź dla nowego i istniejącego adresu.
        return jsonResponse({
          'message': 'Sprawdź skrzynkę e-mail, żeby dokończyć rejestrację.',
        }, statusCode: 202);
      },
    })
    ..methods('/auth/verify-email', {
      'POST': (Request request) async {
        final body = await readBody(request, TokenConfirmation.fromJson);
        if (!accounts.verifyEmail(body.token)) throw _invalidToken;
        return Response(204);
      },
    })
    ..methods('/auth/password-reset', {
      'POST': (Request request) async {
        final body = await readBody(
          request,
          PasswordResetRequest.fromJson,
          validate: (r) => [?validateEmail(r.email)],
        );
        await accounts.requestPasswordReset(body.email);
        return jsonResponse({
          'message': 'Jeśli konto istnieje, wysłaliśmy link do resetu hasła.',
        }, statusCode: 202);
      },
    })
    ..methods('/auth/password-reset/confirm', {
      'POST': (Request request) async {
        final body = await readBody(
          request,
          TokenConfirmation.fromJson,
          validate: (c) => [
            if (c.password case final password?)
              ?validatePassword(password)
            else
              const FieldError('password', 'jest wymagane'),
          ],
        );
        if (!await accounts.resetPassword(body.token, body.password!)) {
          throw _invalidToken;
        }
        return Response(204);
      },
    });
}
