import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';

import 'pliki.dart';

/// Zamienia każdy upuszczony katalog na jego pliki .txt i .md (bez
/// podkatalogów), w kolejności nazw. Pliki przechodzą bez zmian.
Future<List<DropItem>> rozwinKatalogi(Iterable<DropItem> elementy) async {
  final wynik = <DropItem>[];
  for (final element in elementy) {
    // macOS przysyła katalog jako DropItemDirectory, Linux jako zwykły
    // DropItemFile, więc o rodzaj pytamy system plików.
    if (!await FileSystemEntity.isDirectory(element.path)) {
      wynik.add(element);
      continue;
    }
    final wpisy = await Directory(element.path).list().toList();
    final sciezki = [
      for (final wpis in wpisy)
        if (wpis is File &&
            rozszerzeniaNotatek.any(wpis.path.toLowerCase().endsWith))
          wpis.path,
    ]..sort();
    wynik.addAll(sciezki.map(DropItemFile.new));
  }
  return wynik;
}
