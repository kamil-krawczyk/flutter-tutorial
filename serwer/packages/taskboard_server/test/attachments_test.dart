// Plik: packages/taskboard_server/test/attachments_test.dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:shelf/shelf.dart';
import 'package:taskboard_server/src/files/attachment_store.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import 'client_test.dart' show clientFor;
import 'helpers.dart';

/// Prawdziwy obraz PNG 400×300.
final png = img.encodePng(img.Image(width: 400, height: 300));

void main() {
  late Handler handler;
  late TaskboardApi api;

  setUp(() async {
    handler = await loggedInHandler(maxBodyBytes: 64 * 1024);
    api = TaskboardApi(
      Uri.parse('http://localhost'),
      client: clientFor(handler),
    );
    final project = await api.createProject(const NewProject(name: 'Dom'));
    await api.createTask(project.id, const NewTask(title: 'Zdjęcia'));
  });

  Future<Response> get(String path) async =>
      handler(Request('GET', Uri.parse('http://localhost$path')));

  test('obraz: zapis, miniatura 200 px, lista, pobranie', () async {
    final attachment = await api.uploadAttachment(1, 'wakacje.png', png);
    expect(attachment.name, endsWith('-wakacje.png'));
    expect(attachment.contentType, 'image/png');
    expect(attachment.hasThumbnail, isTrue);
    expect((await api.listAttachments(1)).single.name, attachment.name);

    final file = await get('/api/tasks/1/attachments/${attachment.name}');
    expect(file.headers['content-type'], 'image/png');
    expect(await file.read().expand((c) => c).length, png.length);

    final thumb = await get(
      '/api/tasks/1/attachments/${attachment.name}/thumbnail',
    );
    final bytes = Uint8List.fromList(
      await thumb.read().expand((c) => c).toList(),
    );
    expect(img.decodeJpg(bytes)!.width, 200);
  });

  test('typ rozpoznawany po treści, nie po nazwie', () async {
    await expectLater(
      api.uploadAttachment(1, 'obraz.png', utf8.encode('to nie jest PNG')),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 415)),
    );
    // PNG udający PDF dostaje właściwe rozszerzenie.
    final a = await api.uploadAttachment(1, 'raport.pdf', png);
    expect(a.name, endsWith('-raport.png'));
  });

  test('nazwa pliku nie wychodzi poza katalog', () async {
    final a = await api.uploadAttachment(1, '../../../etc/passwd.png', png);
    expect(a.name, matches(RegExp(r'^[0-9a-f]+-passwd\.png$')));
  });

  test('za duża treść to 413', () async {
    await expectLater(
      api.uploadAttachment(1, 'duzy.png', Uint8List(100 * 1024)),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 413)),
    );
  });

  test('usunięcie zadania usuwa załączniki', () async {
    final a = await api.uploadAttachment(1, 'x.png', png);
    await api.deleteTask(1);
    expect((await get('/api/tasks/1/attachments/${a.name}')).statusCode, 404);
  });

  test('safeFileName', () {
    expect(safeFileName('Zdjęcie z wakacji.jpg'), 'Zdj_cie_z_wakacji.jpg');
    expect(safeFileName(r'C:\Users\ala\..\plan.pdf'), 'plan.pdf');
    expect(safeFileName('...'), 'plik');
    expect(safeFileName(null), 'plik');
  });

  test('multipart bez pola file to 422', () async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('http://localhost/api/tasks/1/attachments'),
    )..fields['opis'] = 'bez pliku';
    final response = await clientFor(handler).send(request);
    expect(response.statusCode, 422);
  });

  group('treść bez content-length (chunked)', () {
    Future<Response> upload(
      Stream<List<int>> Function(Stream<List<int>>) f,
    ) async {
      final request = http.MultipartRequest('POST', Uri.parse('http://x/'))
        ..files.add(
          http.MultipartFile.fromBytes('file', png, filename: 'a.png'),
        );
      final body = request.finalize();
      return handler(
        Request(
          'POST',
          Uri.parse('http://localhost/api/tasks/1/attachments'),
          headers: {'content-type': request.headers['content-type']!},
          body: f(body),
        ),
      );
    }

    test('ponad limit: 413, a nie zawieszenie', () async {
      final response = await upload((body) async* {
        yield* body;
        yield Uint8List(100 * 1024);
      });
      expect(response.statusCode, 413);
    });

    test('ucięty formularz: 400, a nie zawieszenie', () async {
      final response = await upload((body) => body.take(1));
      expect(response.statusCode, 400);
    });

    test('formularz ucięty w środku pliku: 400 po timeoucie', () async {
      final response = await upload((body) async* {
        final bytes = await body.expand((chunk) => chunk).toList();
        yield bytes.sublist(0, bytes.length - 10);
      });
      expect(response.statusCode, 400);
    });
  });
}
