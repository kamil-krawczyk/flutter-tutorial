import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';
import 'preferencje.dart';

part 'jezyk.g.dart';

/// Zapisana wartość „jak w systemie”, odróżniona od braku zapisu.
const jakWSystemie = 'system';

/// Wybór użytkownika: kod języka (pl, en) albo null, czyli „jak w systemie”.
@Riverpod(keepAlive: true)
class WybranyJezyk extends _$WybranyJezyk {
  static const klucz = 'przelacz.jezyk';

  @override
  String? build() {
    final zapisany = ref.watch(preferencjeProvider).getString(klucz);
    final znane = {
      for (final jezyk in AppLocalizations.supportedLocales) jezyk.languageCode,
    };
    return switch (zapisany ?? jezykUruchomienia()?.languageCode) {
      final kod? when znane.contains(kod) => kod,
      // Brak wyboru, „system” albo język, którego ta wersja nie zna.
      _ => null,
    };
  }

  Future<void> ustaw(String? kod) async {
    state = kod;
    await ref.read(preferencjeProvider).setString(klucz, kod ?? jakWSystemie);
  }
}

/// Lista języków systemu, aktualna także po zmianie w trakcie działania.
@Riverpod(keepAlive: true)
class JezykiSystemu extends _$JezykiSystemu with WidgetsBindingObserver {
  @override
  List<Locale> build() {
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    ref.onDispose(() => binding.removeObserver(this));
    return binding.platformDispatcher.locales;
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    state = locales ?? const [];
  }
}

/// Wartość dla MaterialApp.locale. Null: „jak w systemie”. Wybrany język
/// dostaje region z listy systemu, jeśli ten język w niej jest (en_GB).
@riverpod
Locale? jezykAplikacji(Ref ref) {
  final kod = ref.watch(wybranyJezykProvider);
  if (kod == null) return null;
  for (final systemowy in ref.watch(jezykiSystemuProvider)) {
    if (systemowy.languageCode == kod) return systemowy;
  }
  return Locale(kod);
}
