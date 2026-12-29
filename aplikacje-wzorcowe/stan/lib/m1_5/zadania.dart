import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_2/zadanie.dart';
import '../m1_3/repozytorium.dart'
    show RepozytoriumZadan, szansaBleduUruchomienia;
import '../m1_3/zadania_serwera.dart' show ponawiajBledySerwera;
import '../m1_4/pamiec_podreczna.dart';
import '../m1_4/repozytorium_szczegolow.dart';

part 'zadania.g.dart';

/// Udawany serwer. Jeden na całą aplikację.
@Riverpod(keepAlive: true)
RepozytoriumZadan repozytorium(Ref ref) {
  return RepozytoriumZadan(szansaBledu: szansaBleduUruchomienia());
}

/// Lista zadań z serwera, tylko do odczytu.
@Riverpod(keepAlive: true)
Future<List<Zadanie>> zadaniaZSerwera(Ref ref) {
  return ref.watch(repozytoriumProvider).pobierz();
}

/// Jedno zadanie po id: rodzina, bo funkcja ma parametr poza ref.
@Riverpod(retry: ponawiajBledySerwera)
Future<Zadanie> zadanie(Ref ref, int id) {
  return ref.watch(repozytoriumProvider).pobierzZadanie(id);
}

/// Szczegóły jednego zadania. Argument rodziny to parametr build.
@Riverpod(retry: ponawiajBledySerwera)
class SzczegolyZadania extends _$SzczegolyZadania {
  @override
  Future<Zadanie> build(int id) {
    debugPrint('szczegóły $id: pobieram');
    ref.onDispose(() => debugPrint('szczegóły $id: onDispose'));
    ref.zachowajPrzez(const Duration(seconds: 30));
    return ref.watch(repozytoriumProvider).pobierzZadanie(id);
  }

  Future<void> przelacz() async {
    final zmienione = await ref.read(repozytoriumProvider).przelacz(id);
    if (!ref.mounted) return;
    state = AsyncData(zmienione);
    ref.invalidate(zadaniaZSerweraProvider);
  }
}
