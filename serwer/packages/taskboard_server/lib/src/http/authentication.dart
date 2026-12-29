// Plik: packages/taskboard_server/lib/src/http/authentication.dart
import 'package:shelf/shelf.dart';

import '../auth/sessions.dart';
import 'errors.dart';

// clientAddress mieszka teraz w forwarded.dart (moduł 8.3); eksport
// sprawia, że dotychczasowe importy działają bez zmian.
export 'forwarded.dart' show ClientAddress;

const _userKey = 'taskboard.user';

extension AuthAccess on Request {
  /// Zalogowany użytkownik albo `null` dla żądania bez tokenu.
  AuthUser? get user => context[_userKey] as AuthUser?;

  /// Zalogowany użytkownik; bez niego `401`.
  AuthUser get requiredUser =>
      user ?? (throw const Unauthorized('Wymagane zalogowanie'));
}

/// Nazwa schematu nie rozróżnia wielkości liter (RFC 9110): `bearer` też
/// jest poprawne.
final _bearer = RegExp(r'^Bearer +(\S+)$', caseSensitive: false);

/// Odczytuje `Authorization: Bearer <token>`. Poprawny token: użytkownik
/// trafia do `context`. Zły token: `401` (nie udajemy, że go nie było).
/// Brak nagłówka: żądanie idzie dalej jako anonimowe.
Middleware authentication(SessionService sessions) {
  return (Handler inner) {
    return (Request request) {
      final header = request.headers['authorization'];
      if (header == null) return inner(request);
      final token = _bearer.firstMatch(header)?[1];
      if (token == null) {
        throw const Unauthorized('Oczekiwano Authorization: Bearer <token>');
      }
      final user = sessions.authenticate(token);
      if (user == null) {
        throw const Unauthorized('Token jest nieprawidłowy albo wygasł');
      }
      return inner(request.change(context: {_userKey: user}));
    };
  };
}

/// Przepuszcza tylko zalogowanych.
Middleware requireUser() {
  return (Handler inner) {
    return (Request request) {
      request.requiredUser;
      return inner(request);
    };
  };
}
