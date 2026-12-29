import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'notatnik.g.dart';

/// Jedna otwarta notatka. Dopóki nie ma pliku ([sciezka] równa null),
/// nazywa się „Bez nazwy N”, a „zapis” zapamiętuje tekst w pamięci.
@immutable
class Notatka {
  const Notatka({
    required this.numer,
    this.tekst = '',
    this.zapisany = '',
    this.sciezka,
    this.koniecLinii = '\n',
  });

  final int numer;
  final String tekst;
  final String zapisany;

  /// Plik notatki (moduł 2.1) albo null.
  final String? sciezka;

  /// Koniec linii w pliku: '\n' albo '\r\n'. Tekst w edytorze ma zawsze '\n'.
  final String koniecLinii;

  bool get niezapisana => tekst != zapisany;

  /// Nazwa pliku bez katalogu (macOS i Linux dzielą ścieżki znakiem /).
  String? get nazwa => sciezka?.substring(sciezka!.lastIndexOf('/') + 1);

  Notatka kopia({String? tekst, String? zapisany, String? sciezka}) => Notatka(
    numer: numer,
    tekst: tekst ?? this.tekst,
    zapisany: zapisany ?? this.zapisany,
    sciezka: sciezka ?? this.sciezka,
    koniecLinii: koniecLinii,
  );
}

/// Otwarte notatki i indeks wybranej (null, gdy nic nie jest otwarte).
@immutable
class StanNotatnika {
  const StanNotatnika({required this.notatki, required this.wybrana});

  final List<Notatka> notatki;
  final int? wybrana;

  Notatka? get biezaca => wybrana == null ? null : notatki[wybrana!];
}

@riverpod
class Notatnik extends _$Notatnik {
  @override
  StanNotatnika build() =>
      const StanNotatnika(notatki: [Notatka(numer: 1)], wybrana: 0);

  void nowa() {
    final numer = state.notatki.fold(0, (n, notatka) => max(n, notatka.numer));
    final notatki = [...state.notatki, Notatka(numer: numer + 1)];
    state = StanNotatnika(notatki: notatki, wybrana: notatki.length - 1);
  }

  /// Otwiera tekst (np. z upuszczonego pliku) jako nową, niezmienioną notatkę.
  void otworz(String tekst, {String? sciezka, String koniecLinii = '\n'}) {
    nowa();
    _zmienBiezaca(
      (notatka) => Notatka(
        numer: notatka.numer,
        tekst: tekst,
        zapisany: tekst,
        sciezka: sciezka,
        koniecLinii: koniecLinii,
      ),
    );
  }

  /// Zastępuje cały stan, np. sesją z poprzedniego uruchomienia (moduł 2.2).
  void przywroc(StanNotatnika stan) => state = stan;

  /// Przenosi notatkę z pozycji [z] na pozycję [na]. Wybrana zostaje wybrana.
  void przenies(int z, int na) {
    final biezaca = state.biezaca;
    final notatki = [...state.notatki];
    notatki.insert(na, notatki.removeAt(z));
    state = StanNotatnika(
      notatki: notatki,
      wybrana: biezaca == null ? null : notatki.indexOf(biezaca),
    );
  }

  void wybierz(int indeks) =>
      state = StanNotatnika(notatki: state.notatki, wybrana: indeks);

  void zmienTekst(String tekst) =>
      _zmienBiezaca((notatka) => notatka.kopia(tekst: tekst));

  void zapisz() =>
      _zmienBiezaca((notatka) => notatka.kopia(zapisany: notatka.tekst));

  /// Notatka [numer] trafiła do pliku [sciezka] z treścią [tekst]. Szuka jej
  /// po numerze, bo w czasie zapisu użytkownik mógł wybrać inną notatkę.
  void zapisano(int numer, {required String sciezka, required String tekst}) {
    state = StanNotatnika(
      notatki: [
        for (final notatka in state.notatki)
          notatka.numer == numer
              ? notatka.kopia(zapisany: tekst, sciezka: sciezka)
              : notatka,
      ],
      wybrana: state.wybrana,
    );
  }

  /// Zamyka wybraną notatkę i wybiera sąsiednią (albo nic).
  void zamknij() {
    final wybrana = state.wybrana;
    if (wybrana == null) return;
    final notatki = [...state.notatki]..removeAt(wybrana);
    state = StanNotatnika(
      notatki: notatki,
      wybrana: notatki.isEmpty
          ? null
          : wybrana.clamp(0, notatki.length - 1).toInt(),
    );
  }

  void _zmienBiezaca(Notatka Function(Notatka) zmiana) {
    final wybrana = state.wybrana;
    if (wybrana == null) return;
    state = StanNotatnika(
      notatki: [
        for (final (i, notatka) in state.notatki.indexed)
          i == wybrana ? zmiana(notatka) : notatka,
      ],
      wybrana: wybrana,
    );
  }
}
