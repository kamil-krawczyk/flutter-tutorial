// Plik: packages/taskboard_server/lib/src/http/routing.dart
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

/// Wszystkie trasy zarejestrowane przez [MethodRouting.methods]: metoda
/// i ścieżka względem routera. Test specyfikacji OpenAPI (moduł 9.1)
/// sprawdza, że każda z nich jest udokumentowana.
final registeredRoutes = <(String, String)>{};

extension MethodRouting on Router {
  /// Rejestruje handlery dla [route] według metody HTTP. Na pozostałe metody
  /// odpowiada `405 Method Not Allowed` z listą dozwolonych w nagłówku `allow`.
  void methods(String route, Map<String, Function> handlers) {
    handlers.forEach((method, handler) {
      registeredRoutes.add((method, route));
      add(method, route, handler);
    });
    final allowed = {
      ...handlers.keys,
      if (handlers.containsKey('GET')) 'HEAD',
    }.join(', ');
    all(route, (Request request) => Response(405, headers: {'allow': allowed}));
  }
}
