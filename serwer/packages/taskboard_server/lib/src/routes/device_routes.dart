// Plik: packages/taskboard_server/lib/src/routes/device_routes.dart
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../http/authentication.dart';
import '../http/body.dart';
import '../http/errors.dart';
import '../http/json.dart';
import '../http/routing.dart';
import '../notify/devices.dart';
import '../observability/audit.dart';

/// `/devices`: rejestracja urządzeń do powiadomień zalogowanego
/// użytkownika. W aplikacji Flutter w tym miejscu trafia token FCM.
void addDeviceRoutes(
  Router api,
  DeviceStore devices, {
  bool allowLocalhostWebhooks = false,
}) {
  api
    ..methods('/devices', {
      'GET': (Request request) => jsonResponse([
        for (final d in devices.list(request.requiredUser.userId)) d.toJson(),
      ]),
      'POST': (Request request) async {
        final input = await readBody(
          request,
          NewDevice.fromJson,
          validate: (NewDevice d) => [
            if (d.kind == DeviceKind.webhook)
              if (webhookUrlProblem(
                    d.address,
                    allowLocalhost: allowLocalhostWebhooks,
                  )
                  case final problem?)
                FieldError('address', problem),
          ],
        );
        final registration = devices.register(
          request.requiredUser.userId,
          input,
        );
        request.audit(
          'device.registered',
          target: 'device:${registration.device.id}',
          details: {'kind': input.kind.name, 'address': input.address},
        );
        return jsonResponse(registration.toJson(), statusCode: 201);
      },
    })
    ..methods('/devices/<id|[0-9]{1,18}>', {
      'DELETE': (Request request, String id) {
        if (!devices.remove(request.requiredUser.userId, int.parse(id))) {
          throw NotFound('Nie ma urządzenia $id');
        }
        request.audit('device.removed', target: 'device:$id');
        return Response(204);
      },
    });
}
