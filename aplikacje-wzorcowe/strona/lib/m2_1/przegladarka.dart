import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'przegladarka_brak.dart'
    if (dart.library.js_interop) 'przegladarka_web.dart';

part 'przegladarka.g.dart';

/// Lista zakupów: tytuł i pozycje.
typedef ListaZakupow = ({String tytul, List<String> pozycje});

/// API przeglądarki, z którego korzysta lista zakupów. Ekran zna tylko ten
/// interfejs, więc w testach w maszynie wirtualnej dostaje atrapę.
abstract interface class Przegladarka {
  /// Kopiuje listę do schowka jako zwykły tekst i jako HTML.
  Future<void> kopiujListe(ListaZakupow lista);

  /// Czy przeglądarka ma systemowe udostępnianie (`navigator.share`).
  bool get umieUdostepniac;

  /// Otwiera systemowe okno udostępniania z linkiem.
  Future<void> udostepnij({required String tytul, required Uri adres});

  /// Drukuje listę zakupów zamiast płótna Fluttera.
  void drukuj(ListaZakupow lista);

  /// Czy przeglądarka woli teraz ciemny motyw.
  bool get ciemnyMotyw;

  /// Każda zmiana preferowanego motywu przeglądarki.
  Stream<bool> get zmianyMotywu;
}

/// Błąd API przeglądarki. [nazwa] to nazwa błędu JavaScriptu (np.
/// NotAllowedError, AbortError) i po niej rozpoznajesz przyczynę;
/// [komunikat] jest dla programisty, nie dla użytkownika.
class BladPrzegladarki implements Exception {
  const BladPrzegladarki(this.nazwa, this.komunikat);

  final String nazwa;
  final String komunikat;

  @override
  String toString() => 'BladPrzegladarki($nazwa: $komunikat)';
}

@Riverpod(keepAlive: true)
Przegladarka przegladarka(Ref ref) => utworzPrzegladarke();

/// Preferowany motyw przeglądarki: wartość od razu, potem każda zmiana.
@riverpod
Stream<bool> ciemnyMotywPrzegladarki(Ref ref) async* {
  final przegladarka = ref.watch(przegladarkaProvider);
  yield przegladarka.ciemnyMotyw;
  yield* przegladarka.zmianyMotywu;
}
