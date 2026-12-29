// plik: lib/m1_3/zadania_serwera.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../m1_2/zadanie.dart';
import 'repozytorium.dart';

/// Lista zadań z serwera, którą użytkownik może też zmieniać.
class ZadaniaSerwera extends AsyncNotifier<List<Zadanie>> {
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

/// Ponawiaj tylko błędy serwera: najwyżej 3 razy, co sekundę.
Duration? ponawiajBledySerwera(int proba, Object blad) {
  if (blad is! BladSerwera || proba >= 3) return null;
  return const Duration(seconds: 1);
}

final zadaniaSerweraProvider =
    AsyncNotifierProvider<ZadaniaSerwera, List<Zadanie>>(
      ZadaniaSerwera.new,
      retry: ponawiajBledySerwera,
    );
