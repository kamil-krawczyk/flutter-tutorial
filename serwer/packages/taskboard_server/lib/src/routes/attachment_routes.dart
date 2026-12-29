// Plik: packages/taskboard_server/lib/src/routes/attachment_routes.dart
import 'dart:async';
import 'dart:typed_data';

import 'package:mime/mime.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_multipart/shelf_multipart.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../auth/access.dart';
import '../data/repository.dart';
import '../http/authentication.dart';
import '../files/attachment_store.dart';
import '../http/errors.dart';
import '../http/json.dart';
import '../http/routing.dart';

const _name = '<name|[A-Za-z0-9][A-Za-z0-9._-]*>';

void addAttachmentRoutes(
  Router api,
  TaskboardRepository repo,
  AttachmentStore store,
) {
  Future<int> task(Request request, String id, ProjectRole minimum) async {
    final taskId = int.parse(id);
    await requireTaskRole(repo, taskId, request.requiredUser, minimum);
    return taskId;
  }

  Future<Response> download(
    Request request,
    String id,
    String name, {
    bool thumbnail = false,
  }) async {
    final file = await store.open(
      await task(request, id, ProjectRole.viewer),
      name,
      thumbnail: thumbnail,
    );
    if (file == null) throw NotFound('Nie ma załącznika $name');
    final type = thumbnail ? 'image/jpeg' : lookupMimeType(name)!;
    return Response.ok(
      file.openRead(),
      headers: {
        'content-type': type,
        'content-length': '${await file.length()}',
        // Obrazy przeglądarka może pokazać, resztę ma pobrać jako plik.
        'content-disposition': type.startsWith('image/')
            ? 'inline'
            : 'attachment; filename="$name"',
      },
    );
  }

  api
    ..methods('/tasks/<id|[0-9]{1,18}>/attachments', {
      'GET': (Request request, String id) async {
        final attachments = await store.list(
          await task(request, id, ProjectRole.viewer),
        );
        return jsonResponse([for (final a in attachments) a.toJson()]);
      },
      'POST': (Request request, String id) async {
        final taskId = await task(request, id, ProjectRole.editor);
        final (filename, bytes) = await _readFile(request);
        final attachment = await store.save(taskId, filename, bytes);
        if (attachment == null) {
          throw UnsupportedMediaType(
            'Dozwolone typy plików: ${allowedContentTypes.join(', ')}',
          );
        }
        return jsonResponse(
          attachment.toJson(),
          statusCode: 201,
          headers: {
            'location':
                '$apiPrefix/tasks/$taskId/attachments/${attachment.name}',
          },
        );
      },
    })
    ..methods('/tasks/<id|[0-9]{1,18}>/attachments/$_name', {
      'GET': (Request request, String id, String name) =>
          download(request, id, name),
    })
    ..methods('/tasks/<id|[0-9]{1,18}>/attachments/$_name/thumbnail', {
      'GET': (Request request, String id, String name) =>
          download(request, id, name, thumbnail: true),
    });
}

/// Czyta pole `file` z formularza `multipart/form-data`.
///
/// Najpierw czytamy całą treść (limit pilnuje middleware `limitBody`),
/// a dopiero potem parsujemy formularz z pamięci. Parser multipart nie
/// przekazuje błędów strumienia źródłowego do strumienia części, więc
/// parsowanie „na żywo” z gniazda zawiesiłoby handler przy przekroczonym
/// limicie. Formularz ucięty w środku pliku zawiesza czytanie części nawet
/// z pamięci, stąd timeout jako bezpiecznik.
Future<(String?, Uint8List)> _readFile(Request request) async {
  if (request.multipart() == null) {
    throw const UnsupportedMediaType('Oczekiwano multipart/form-data');
  }
  final body = BytesBuilder(copy: false);
  await request.read().forEach(body.add);
  final form = request.change(body: body.takeBytes()).formData()!;

  Future<(String?, Uint8List)> firstFile() async {
    await for (final field in form.formData) {
      if (field.name == 'file') {
        return (field.filename, await field.part.readBytes());
      }
    }
    throw const ValidationFailed([FieldError('file', 'brak pliku')]);
  }

  try {
    return await firstFile().timeout(const Duration(seconds: 5));
  } on MimeMultipartException catch (e) {
    throw BadRequest('Niepoprawne dane multipart: ${e.message}');
  } on TimeoutException {
    throw const BadRequest('Niekompletne dane multipart');
  }
}
