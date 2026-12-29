// Plik: packages/taskboard_server/lib/src/http/app_version.dart
import 'package:shelf/shelf.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import 'errors.dart';

/// Odrzuca żądania aplikacji starszych niż [minimum] (`426` z typem
/// `upgrade-required`).
///
/// Żądania bez nagłówka przechodzą: wysyłają je curl, skrypty
/// i integracje, które nie są „aplikacją” w żadnej wersji. Zawsze
/// przechodzą też `/health` i `/api/info`: z drugiego aplikacja może się
/// dowiedzieć, jakiej wersji serwer wymaga.
Middleware requireAppVersion(AppVersion minimum) {
  return (Handler inner) {
    return (Request request) {
      final header = request.headers[appVersionHeader];
      final path = '/${request.url.path}';
      if (header == null || path == healthPath || path == infoPath) {
        return inner(request);
      }
      final version =
          AppVersion.tryParse(header) ??
          (throw BadRequest('$appVersionHeader: oczekiwano wersji 1.2.3'));
      if (version < minimum) {
        throw UpgradeRequired(
          'Ta wersja aplikacji ($version) nie jest już obsługiwana. '
          'Minimalna wersja: $minimum.',
        );
      }
      return inner(request);
    };
  };
}
