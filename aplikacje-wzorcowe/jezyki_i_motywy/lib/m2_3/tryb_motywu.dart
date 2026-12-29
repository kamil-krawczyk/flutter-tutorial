import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_4/preferencje.dart';
import '../wspolne/aplikacja.dart';

part 'tryb_motywu.g.dart';

/// Tryb motywu wybrany przez użytkownika: jasny, ciemny albo jak w systemie.
@Riverpod(keepAlive: true)
class WybranyMotyw extends _$WybranyMotyw {
  static const klucz = 'animacja.motyw';

  @override
  ThemeMode build() {
    final zapisany = ref.watch(preferencjeProvider).getString(klucz);
    // Brak zapisu albo nazwa nieznana tej wersji: wartość początkowa.
    return ThemeMode.values.asNameMap()[zapisany] ?? trybMotywuUruchomienia();
  }

  Future<void> ustaw(ThemeMode tryb) async {
    state = tryb;
    await ref.read(preferencjeProvider).setString(klucz, tryb.name);
  }
}
