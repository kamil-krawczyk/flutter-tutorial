import 'package:desktop_drop/desktop_drop.dart';

/// Rozszerzenia plików, które notatnik otwiera jako notatki.
const rozszerzeniaNotatek = ['.txt', '.md'];

/// Wynik upuszczenia: teksty do otwarcia i nazwy pominiętych plików.
typedef Upuszczone = ({List<String> teksty, List<String> pominiete});

/// Czyta upuszczone pliki tekstowe. Pliki o innym rozszerzeniu albo takie,
/// których nie da się przeczytać jako UTF-8, trafiają do pominiętych.
Future<Upuszczone> wczytajUpuszczone(Iterable<DropItem> elementy) async {
  final teksty = <String>[];
  final pominiete = <String>[];
  for (final plik in elementy.whereType<DropItemFile>()) {
    final nazwa = plik.name.toLowerCase();
    if (!rozszerzeniaNotatek.any(nazwa.endsWith)) {
      pominiete.add(plik.name);
      continue;
    }
    try {
      teksty.add(await plik.readAsString());
    } on Exception {
      // Np. bajty, które nie są poprawnym UTF-8, albo brak dostępu.
      pominiete.add(plik.name);
    }
  }
  return (teksty: teksty, pominiete: pominiete);
}
