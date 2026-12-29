import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../dane/preferencje.dart';
import '../../wspolne/motyw.dart';
import '../../wspolne/rama.dart';
import '../../wspolne/skorki.dart';
import 'wyglad.dart';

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

/// Język z adresu strony (web 4.1): wygrywa z zapisanym wyborem, ale go
/// nie nadpisuje. Wybór w ustawieniach zapisuje się jak zwykle.
class JezykZAdresu extends JezykAplikacji {
  JezykZAdresu(this.jezyk);

  final Locale jezyk;

  @override
  Future<Locale?> build() async => jezyk;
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

/// Akcent, skórka i dostępność, zapisane razem jako jeden JSON.
@Riverpod(keepAlive: true)
class UstawieniaWygladu extends _$UstawieniaWygladu {
  static const klucz = 'ustawienia.wyglad';

  @override
  Future<Wyglad> build() async {
    final zapisany = await ref.watch(preferencjeProvider).getString(klucz);
    return zapisany == null ? const Wyglad() : Wyglad.zJson(zapisany);
  }

  /// Zmienia wygląd, np. `zmien((w) => w.copyWith(akcent: 'zielony'))`.
  Future<void> zmien(Wyglad Function(Wyglad) zmiana) async {
    await _poWczytaniu(future);
    final nowy = zmiana(state.value ?? const Wyglad());
    state = AsyncData(nowy);
    await ref.read(preferencjeProvider).setString(klucz, nowy.doJson());
  }
}

/// Motywy zwykłe i motywy wysokiego kontrastu.
typedef Motywy = ({
  ThemeData jasny,
  ThemeData ciemny,
  ThemeData kontrastowyJasny,
  ThemeData kontrastowyCiemny,
});

/// Motywy z wybranego wyglądu. Skórka marki ma własny kolor i wariant
/// fidelity (kolor marki rozpoznawalny), pozostałe biorą akcent.
@riverpod
Motywy motywy(Ref ref) {
  final wyglad = ref.watch(ustawieniaWygladuProvider).value ?? const Wyglad();
  final wybrana = skorka(wyglad.skorka);
  ThemeData dla(Brightness jasnosc, double kontrast) => motyw(
    jasnosc,
    zrodlo: wybrana.marka ?? akcenty[wyglad.akcent] ?? kolorZrodlowy,
    wariant: wybrana.marka == null
        ? DynamicSchemeVariant.tonalSpot
        : DynamicSchemeVariant.fidelity,
    kontrast: kontrast,
    promien: wybrana.promien,
    wiekszeKontrolki: wyglad.wiekszeKontrolki,
  );
  return (
    jasny: dla(Brightness.light, 0),
    ciemny: dla(Brightness.dark, 0),
    kontrastowyJasny: dla(Brightness.light, 1),
    kontrastowyCiemny: dla(Brightness.dark, 1),
  );
}

/// Czeka na koniec wczytywania, także nieudanego: po błędzie odczytu
/// wybór i tak ma się dać zmienić.
Future<void> _poWczytaniu(Future<Object?> wczytanie) =>
    wczytanie.then((_) {}, onError: (Object _) {});
