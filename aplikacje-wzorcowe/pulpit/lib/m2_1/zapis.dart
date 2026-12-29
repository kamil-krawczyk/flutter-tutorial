// plik: lib/m2_1/zapis.dart
import 'dart:io';
import 'dart:typed_data';

/// Zapisuje plik tak, żeby nigdy nie został w połowie zapisany: bajty
/// trafiają najpierw do pliku tymczasowego w tym samym katalogu, a potem
/// rename zamienia go z docelowym w jednym kroku.
Future<void> zapiszAtomowo(String sciezka, Uint8List bajty) async {
  final tymczasowy = File('$sciezka.zapis');
  try {
    await tymczasowy.writeAsBytes(bajty, flush: true);
    await tymczasowy.rename(sciezka);
  } on PathAccessException {
    // Brak prawa do tworzenia plików w katalogu (np. piaskownica macOS
    // daje dostęp tylko do wybranego pliku): zapis wprost.
    await _usun(tymczasowy);
    await File(sciezka).writeAsBytes(bajty, flush: true);
  } on FileSystemException {
    // Np. brak miejsca na dysku: oryginał zostaje nietknięty.
    await _usun(tymczasowy);
    rethrow;
  }
}

Future<void> _usun(File plik) async {
  try {
    await plik.delete();
  } on FileSystemException {
    // Pliku nie ma albo nie da się go usunąć: ważniejszy jest pierwszy błąd.
  }
}
