// Plik: packages/taskboard_server/lib/src/files/attachment_store.dart
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:mime/mime.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

/// Typy plików, które przyjmujemy. Typ rozpoznajemy po zawartości,
/// a nie po nagłówku od klienta ani po rozszerzeniu.
const allowedContentTypes = {
  'image/png',
  'image/jpeg',
  'image/gif',
  'image/webp',
  'application/pdf',
};

const _imageTypes = {'image/png', 'image/jpeg', 'image/gif'};
const _thumbnailSuffix = '.thumb.jpg';

/// Załączniki zadań na dysku: `<dataDir>/attachments/<idZadania>/<nazwa>`.
class AttachmentStore {
  final String root;
  final _random = Random.secure();

  AttachmentStore(String dataDir) : root = '$dataDir/attachments';

  Directory _dir(int taskId) => Directory('$root/$taskId');

  Future<List<Attachment>> list(int taskId) async {
    final dir = _dir(taskId);
    if (!await dir.exists()) return const [];
    final files = await dir
        .list()
        .where((e) => e is File && !e.path.endsWith(_thumbnailSuffix))
        .cast<File>()
        .toList();
    return [for (final file in files..sort(_byPath)) await _describe(file)];
  }

  /// Zapisuje treść pod nową, bezpieczną nazwą. Zwraca `null`, gdy typ
  /// pliku jest niedozwolony. Typ rozpoznajemy po sygnaturze (pierwszych
  /// bajtach), a rozszerzenie nazwy na dysku nadajemy według tego typu.
  Future<Attachment?> save(
    int taskId,
    String? filename,
    Uint8List bytes,
  ) async {
    final detected = lookupMimeType(
      '',
      headerBytes: bytes.take(defaultMagicNumbersMaxLength).toList(),
    );
    if (detected == null || !allowedContentTypes.contains(detected)) {
      return null;
    }

    final dir = await _dir(taskId).create(recursive: true);
    final base = safeFileName(filename).split('.').first;
    final name = '${_randomPrefix()}-$base.${extensionFromMime(detected)}';
    final file = await File('${dir.path}/$name').writeAsBytes(bytes);

    if (_imageTypes.contains(detected)) {
      // Dekodowanie i skalowanie obrazu to ciężka praca procesora:
      // robimy ją w osobnym isolacie, żeby nie blokować serwera.
      final thumbnail = await Isolate.run(() => makeThumbnail(bytes));
      if (thumbnail != null) {
        await File('${file.path}$_thumbnailSuffix').writeAsBytes(thumbnail);
      }
    }
    return _describe(file);
  }

  /// Plik załącznika albo `null`, gdy nie istnieje.
  Future<File?> open(int taskId, String name, {bool thumbnail = false}) async {
    final file = File(
      '${_dir(taskId).path}/$name${thumbnail ? _thumbnailSuffix : ''}',
    );
    return await file.exists() ? file : null;
  }

  Future<void> deleteAll(int taskId) async {
    final dir = _dir(taskId);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<Attachment> _describe(File file) async => Attachment(
    name: file.uri.pathSegments.last,
    size: await file.length(),
    contentType: lookupMimeType(file.path) ?? 'application/octet-stream',
    hasThumbnail: await File('${file.path}$_thumbnailSuffix').exists(),
  );

  String _randomPrefix() => _random.nextInt(1 << 32).toRadixString(16);

  static int _byPath(File a, File b) => a.path.compareTo(b.path);
}

/// Nazwa pliku bez ścieżek i znaków specjalnych, najwyżej 100 znaków.
String safeFileName(String? original) {
  final base = (original ?? '').split(RegExp(r'[/\\]')).last;
  final cleaned = base
      .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')
      .replaceFirst(RegExp(r'^[._]+'), '');
  if (cleaned.isEmpty) return 'plik';
  return cleaned.length > 100
      ? cleaned.substring(cleaned.length - 100)
      : cleaned;
}

/// Największy obraz, dla którego robimy miniaturę. Mały plik może opisywać
/// ogromny obraz: dekodowanie 100 mln pikseli zajmuje setki megabajtów.
const maxImagePixels = 50 * 1000 * 1000;

/// Miniatura JPEG o szerokości 200 pikseli albo `null` dla obrazu
/// uszkodzonego lub zbyt dużego. Funkcja najwyższego poziomu: można ją
/// wywołać w `Isolate.run`.
Uint8List? makeThumbnail(Uint8List bytes) {
  try {
    final decoder = img.findDecoderForData(bytes);
    // Same wymiary z nagłówka, jeszcze bez dekodowania pikseli.
    final info = decoder?.startDecode(bytes);
    if (info == null || info.width * info.height > maxImagePixels) return null;
    final image = decoder!.decode(bytes, frame: 0);
    if (image == null) return null;
    final thumbnail = img.copyResize(image, width: min(200, image.width));
    return img.encodeJpg(thumbnail, quality: 80);
  } catch (_) {
    // Uszkodzone dane: dekodery rzucają ImageException, ale też RangeError.
    return null;
  }
}
