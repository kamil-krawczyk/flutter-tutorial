import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../m1_2/zadanie.dart';
import 'repozytorium.dart';
import 'zadania_serwera.dart';

/// Przełączanie bez czekania na serwer; po błędzie powrót do stanu sprzed.
class ZadaniaOptymistycznie extends ZadaniaSerwera {
  @override
  Future<void> przelacz(int id) async {
    final przed = state.requireValue;
    state = AsyncData([
      for (final z in przed) z.id == id ? z.copyWith(zrobione: !z.zrobione) : z,
    ]);
    try {
      await ref.read(repozytoriumProvider).przelacz(id);
    } on BladSerwera {
      if (ref.mounted) state = AsyncData(przed);
      rethrow;
    }
  }
}

final zadaniaOptymistycznieProvider =
    AsyncNotifierProvider<ZadaniaOptymistycznie, List<Zadanie>>(
      ZadaniaOptymistycznie.new,
      retry: ponawiajBledySerwera,
    );
