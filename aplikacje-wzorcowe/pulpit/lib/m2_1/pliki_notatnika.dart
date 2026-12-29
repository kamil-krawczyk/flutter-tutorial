import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../m1_2/notatnik.dart';
import '../m1_5/pliki.dart' show rozszerzeniaNotatek;
import 'ostatnie.dart';
import 'tekst_pliku.dart';
import 'zapis.dart';

part 'pliki_notatnika.g.dart';

/// Nazwa pliku bez katalogu (macOS i Linux dzielą ścieżki znakiem /).
String nazwaPliku(String sciezka) =>
    sciezka.substring(sciezka.lastIndexOf('/') + 1);

/// Katalog pliku: tam zaczynają okna dialogowe.
String katalogPliku(String sciezka) =>
    sciezka.substring(0, sciezka.lastIndexOf('/'));

/// Błąd odczytu albo zapisu pliku [sciezka]. [przyczyna] to wyjątek
/// z dart:io (FileSystemException) albo dekodowania (FormatException).
class BladPliku implements Exception {
  const BladPliku(this.sciezka, this.przyczyna);

  final String sciezka;
  final Object przyczyna;
}

/// Komunikat dla użytkownika: nazwa pliku i powód (powód od systemu).
String komunikatBledu(AppLocalizations l10n, BladPliku blad) {
  final nazwa = nazwaPliku(blad.sciezka);
  return switch (blad.przyczyna) {
    FormatException() => l10n.plikiNieUtf8(nazwa),
    FileSystemException(:final osError, :final message) => l10n.plikiBlad(
      nazwa,
      osError?.message ?? message,
    ),
    final inna => l10n.plikiBlad(nazwa, '$inna'),
  };
}

/// Pytanie, czy zastąpić istniejący plik [nazwa]; zadaje je ekran.
typedef CzyNadpisac = Future<bool> Function(String nazwa);

@Riverpod(keepAlive: true)
PlikiNotatnika plikiNotatnika(Ref ref) => PlikiNotatnika(ref);

/// Polecenia menu Plik, które czytają i zapisują pliki na dysku.
class PlikiNotatnika {
  PlikiNotatnika(this._ref);

  final Ref _ref;

  Notatnik get _notatnik => _ref.read(notatnikProvider.notifier);
  OstatnioOtwierane get _ostatnie =>
      _ref.read(ostatnioOtwieraneProvider.notifier);

  /// Plik > Otwórz… [katalog] to miejsce startu okna (domyślnie katalog
  /// pliku bieżącej notatki).
  Future<void> otworz(AppLocalizations l10n, {String? katalog}) async {
    final plik = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: l10n.plikiFiltr, extensions: rozszerzeniaNotatek),
      ],
      initialDirectory: katalog ?? _katalogBiezacej(),
      confirmButtonText: l10n.plikiPrzyciskOtworz,
    );
    if (plik == null) return; // Anuluj
    await wczytaj(plik.path);
  }

  /// Plik > Otwórz ostatnie > [sciezka].
  Future<void> otworzOstatni(AppLocalizations l10n, String sciezka) async {
    try {
      await wczytaj(sciezka);
    } on BladPliku catch (blad) {
      if (blad.przyczyna is PathAccessException) {
        // Brak dostępu, np. w piaskownicy macOS po ponownym uruchomieniu:
        // okno otwierania w katalogu pliku, żeby użytkownik wskazał go znowu.
        return otworz(l10n, katalog: katalogPliku(sciezka));
      }
      await _ostatnie.usun(sciezka); // pliku nie ma albo jest uszkodzony
      rethrow;
    }
  }

  /// Plik > Zapisz: do pliku notatki, a gdy go nie ma, jak Zapisz jako…
  Future<void> zapisz(AppLocalizations l10n, CzyNadpisac czyNadpisac) async {
    final notatka = _ref.read(notatnikProvider).biezaca;
    if (notatka == null) return;
    final sciezka = notatka.sciezka;
    if (sciezka == null) return zapiszJako(l10n, czyNadpisac);
    await _zapisz(notatka, sciezka);
  }

  /// Plik > Zapisz jako…
  Future<void> zapiszJako(
    AppLocalizations l10n,
    CzyNadpisac czyNadpisac,
  ) async {
    final notatka = _ref.read(notatnikProvider).biezaca;
    if (notatka == null) return;
    final miejsce = await getSaveLocation(
      initialDirectory: _katalogBiezacej(),
      suggestedName: notatka.nazwa ?? '${l10n.menuBezNazwy(notatka.numer)}.txt',
      confirmButtonText: l10n.menuZapisz,
    );
    if (miejsce == null) return; // Anuluj
    final sciezka = miejsce.path;
    // Okno GTK z file_selector nie pyta o nadpisanie; panel macOS pyta sam.
    if (defaultTargetPlatform == TargetPlatform.linux &&
        await File(sciezka).exists() &&
        !await czyNadpisac(nazwaPliku(sciezka))) {
      return;
    }
    await _zapisz(notatka, sciezka);
    await _ostatnie.dodaj(sciezka);
  }

  /// Otwiera plik o znanej ścieżce jako notatkę (albo wybiera już otwarty)
  /// i dopisuje go do ostatnich.
  Future<void> wczytaj(String sciezka) async {
    final otwarte = _ref.read(notatnikProvider).notatki;
    final indeks = otwarte.indexWhere((n) => n.sciezka == sciezka);
    if (indeks >= 0) {
      _notatnik.wybierz(indeks); // już otwarty: bez drugiej kopii
    } else {
      final TekstPliku plik;
      try {
        plik = odczytajTekst(await File(sciezka).readAsBytes());
      } on Exception catch (e) {
        throw BladPliku(sciezka, e);
      }
      _notatnik.otworz(
        plik.tekst,
        sciezka: sciezka,
        koniecLinii: plik.koniecLinii,
      );
    }
    await _ostatnie.dodaj(sciezka);
  }

  String? _katalogBiezacej() {
    final sciezka = _ref.read(notatnikProvider).biezaca?.sciezka;
    return sciezka == null ? null : katalogPliku(sciezka);
  }

  Future<void> _zapisz(Notatka notatka, String sciezka) async {
    try {
      await zapiszAtomowo(
        sciezka,
        zakodujTekst(notatka.tekst, notatka.koniecLinii),
      );
    } on FileSystemException catch (e) {
      throw BladPliku(sciezka, e);
    }
    _notatnik.zapisano(notatka.numer, sciezka: sciezka, tekst: notatka.tekst);
  }
}
