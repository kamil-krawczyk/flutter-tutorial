import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../dane/preferencje.dart';
import '../../wspolne/rama.dart';

part 'ustawienia.g.dart';

/// Zapisana wartość „jak w systemie”, odróżniona od braku zapisu.
const _systemowy = 'system';

/// Język wybrany w ustawieniach; null: język systemu albo przeglądarki.
/// Bez zapisanego wyboru: --dart-define=JEZYK albo system.
@Riverpod(keepAlive: true)
class JezykAplikacji extends _$JezykAplikacji {
  static const klucz = 'ustawienia.jezyk';

  @override
  Future<Locale?> build() async {
    final zapisany = await ref.watch(preferencjeProvider).getString(klucz);
    return switch (zapisany) {
      null => jezykUruchomienia(),
      _systemowy => null,
      final kod => Locale(kod),
    };
  }

  Future<void> ustaw(Locale? jezyk) async {
    // Wynik trwającego build nadpisałby wybór: najpierw koniec wczytywania.
    await _poWczytaniu(future);
    // Potem stan: interfejs zmienia się od razu, zapis idzie za nim.
    state = AsyncData(jezyk);
    await ref
        .read(preferencjeProvider)
        .setString(klucz, jezyk?.languageCode ?? _systemowy);
  }
}

/// Tryb motywu wybrany w ustawieniach (system, jasny, ciemny).
/// Bez zapisanego wyboru: --dart-define=MOTYW albo system.
@Riverpod(keepAlive: true)
class TrybMotywu extends _$TrybMotywu {
  static const klucz = 'ustawienia.motyw';

  @override
  Future<ThemeMode> build() async {
    final zapisany = await ref.watch(preferencjeProvider).getString(klucz);
    // Nieznana nazwa (np. z innej wersji aplikacji) to brak wyboru.
    return ThemeMode.values.asNameMap()[zapisany] ?? trybMotywuUruchomienia();
  }

  Future<void> ustaw(ThemeMode tryb) async {
    await _poWczytaniu(future);
    state = AsyncData(tryb);
    await ref.read(preferencjeProvider).setString(klucz, tryb.name);
  }
}

/// Czeka na koniec wczytywania, także nieudanego: po błędzie odczytu
/// wybór i tak ma się dać zmienić.
Future<void> _poWczytaniu(Future<Object?> wczytanie) =>
    wczytanie.then((_) {}, onError: (Object _) {});
