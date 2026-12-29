import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../wspolne/aplikacja.dart';

part 'ustawienia.g.dart';

/// Czy obok edytora widać listę otwartych notatek (menu Widok).
@riverpod
class PokazListe extends _$PokazListe {
  @override
  bool build() => true;

  void ustaw(bool wartosc) => state = wartosc;
}

/// Język wybrany w menu Widok; null: jak w systemie. Bez zapisu między
/// uruchomieniami (zapis pokazuje i18n 1.4).
@riverpod
class JezykAplikacji extends _$JezykAplikacji {
  @override
  Locale? build() => jezykUruchomienia();

  void ustaw(Locale jezyk) => state = jezyk;
}
