import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'magazyn_brak.dart' if (dart.library.js_interop) 'magazyn_web.dart';

part 'magazyn.g.dart';

/// Magazyn przeglądarki: limity, trwałość i localStorage tej strony.
abstract interface class MagazynPrzegladarki {
  /// `navigator.storage.estimate()`: zajęte bajty i limit dla originu.
  Future<({int zajete, int limit})> szacunek();

  /// `navigator.storage.persisted()`: czy dane są chronione przed usunięciem.
  Future<bool> trwaly();

  /// `navigator.storage.persist()`: prośba o ochronę; wynik to decyzja.
  Future<bool> poprosOTrwalosc();

  /// Klucze w `localStorage` tej strony, posortowane.
  List<String> kluczeLocalStorage();
}

@Riverpod(keepAlive: true)
MagazynPrzegladarki magazyn(Ref ref) => utworzMagazyn();

/// Stan magazynu do pokazania na ekranie.
typedef StanMagazynu = ({
  int zajete,
  int limit,
  bool trwaly,
  List<String> klucze,
});

@riverpod
Future<StanMagazynu> stanMagazynu(Ref ref) async {
  final magazyn = ref.watch(magazynProvider);
  final (:zajete, :limit) = await magazyn.szacunek();
  return (
    zajete: zajete,
    limit: limit,
    trwaly: await magazyn.trwaly(),
    klucze: magazyn.kluczeLocalStorage(),
  );
}
