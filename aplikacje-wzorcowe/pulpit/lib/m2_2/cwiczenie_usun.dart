import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

/// Usuwa wszystko, co aplikacja zostawiła na dysku: zawartość podanych
/// katalogów (np. danych i pamięci podręcznej) i preferencje.
Future<void> usunDaneAplikacji(
  List<Directory> katalogi,
  SharedPreferencesWithCache preferencje,
) async {
  for (final katalog in katalogi) {
    if (!await katalog.exists()) continue;
    await for (final element in katalog.list()) {
      await element.delete(recursive: true);
    }
  }
  await preferencje.clear();
}
