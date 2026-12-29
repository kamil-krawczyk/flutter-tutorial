// plik: lib/m1_5/cwiczenie_zadania_serwera.dart
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_2/zadanie.dart';
import '../m1_3/zadania_serwera.dart' show ponawiajBledySerwera;
import 'zadania.dart';

part 'cwiczenie_zadania_serwera.g.dart';

/// ZadaniaSerwera z modułu 1.3, zapisane z adnotacją.
@Riverpod(keepAlive: true, retry: ponawiajBledySerwera)
class ZadaniaSerwera extends _$ZadaniaSerwera {
  @override
  Future<List<Zadanie>> build() {
    return ref.watch(repozytoriumProvider).pobierz();
  }

  Future<void> dodaj(String tytul) async {
    final nowe = await ref.read(repozytoriumProvider).dodaj(tytul);
    if (!ref.mounted) return;
    if (!state.hasValue) {
      // Listy jeszcze nie ma, więc nie ma do czego dopisać: wczytaj ją od nowa.
      ref.invalidateSelf();
      return;
    }
    state = AsyncData([...state.requireValue, nowe]);
  }

  Future<void> przelacz(int id) async {
    final zmienione = await ref.read(repozytoriumProvider).przelacz(id);
    if (!ref.mounted) return;
    state = AsyncData([
      for (final z in state.requireValue) z.id == id ? zmienione : z,
    ]);
  }

  Future<void> usun(int id) async {
    await ref.read(repozytoriumProvider).usun(id);
    if (!ref.mounted) return;
    state = AsyncData([
      for (final z in state.requireValue)
        if (z.id != id) z,
    ]);
  }
}
