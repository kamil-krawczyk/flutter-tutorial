import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../m1_1/preferencje.dart';
import '../m2_1/ostatnie.dart';
import '../m2_1/pliki_notatnika.dart';
import 'zakladki_api.g.dart';

part 'zakladki.g.dart';

/// API wygenerowane przez Pigeon; testy podstawiają atrapę.
@Riverpod(keepAlive: true)
ZakladkiApi zakladkiApi(Ref ref) => ZakladkiApi();

/// Zakładki plików z listy ostatnich: ścieżka → zakładka (base64).
@Riverpod(keepAlive: true)
class ZakladkiPlikow extends _$ZakladkiPlikow {
  static const klucz = 'pliki.zakladki';

  @override
  Map<String, String> build() {
    final json = ref.watch(preferencjeProvider).getString(klucz);
    if (json == null) return const {};
    return Map<String, String>.from(jsonDecode(json) as Map);
  }

  /// Tworzy zakładkę pliku, póki aplikacja ma do niego dostęp, i usuwa
  /// zakładki plików, których nie ma już na liście ostatnich.
  Future<void> zapamietaj(String sciezka) async {
    final zakladki = {
      for (final s in ref.read(ostatnioOtwieraneProvider))
        s: ?state[s], // bez wpisu, gdy pliku nie ma w state
    };
    if (!zakladki.containsKey(sciezka)) {
      try {
        final dane = await ref.read(zakladkiApiProvider).utworz(sciezka);
        if (dane != null) zakladki[sciezka] = base64Encode(dane);
      } on PlatformException {
        // Brak dostępu do pliku: zostaje sama ścieżka, jak w module 2.1.
      }
    }
    await _ustaw(zakladki);
  }

  /// Przywraca dostęp do pliku z zakładki i zwraca jego obecną ścieżkę
  /// (plik mógł zostać przeniesiony). Null: zakładki nie ma albo nie działa.
  Future<String?> przywroc(String sciezka) async {
    final zakladka = state[sciezka];
    if (zakladka == null) return null;
    try {
      final plik = await ref
          .read(zakladkiApiProvider)
          .otworz(base64Decode(zakladka));
      // Nieaktualną zakładkę zapamietaj utworzy od nowa po wczytaniu pliku.
      if (plik.nieaktualna) await _ustaw({...state}..remove(sciezka));
      return plik.sciezka;
    } on PlatformException {
      await _ustaw({...state}..remove(sciezka));
      return null;
    }
  }

  Future<void> _ustaw(Map<String, String> zakladki) async {
    state = zakladki;
    await ref.read(preferencjeProvider).setString(klucz, jsonEncode(zakladki));
  }
}

/// Polecenia menu Plik z modułu 2.1, które zapamiętują zakładki plików
/// i przywracają z nich dostęp przy „Otwórz ostatnie”.
class PlikiZZakladkami extends PlikiNotatnika {
  PlikiZZakladkami(super.ref) : _ref = ref;

  final Ref _ref;

  ZakladkiPlikow get _zakladki => _ref.read(zakladkiPlikowProvider.notifier);

  @override
  Future<void> wczytaj(String sciezka) async {
    await super.wczytaj(sciezka); // tu aplikacja ma dostęp do pliku
    await _zakladki.zapamietaj(sciezka);
  }

  @override
  Future<void> zapiszJako(
    AppLocalizations l10n,
    CzyNadpisac czyNadpisac,
  ) async {
    await super.zapiszJako(l10n, czyNadpisac);
    final ostatnie = _ref.read(ostatnioOtwieraneProvider);
    if (ostatnie.isNotEmpty) await _zakladki.zapamietaj(ostatnie.first);
  }

  @override
  Future<void> otworzOstatni(AppLocalizations l10n, String sciezka) async {
    final teraz = await _zakladki.przywroc(sciezka);
    if (teraz != null && teraz != sciezka) {
      // Plik przeniesiony: na liście zostaje nowa ścieżka.
      await _ref.read(ostatnioOtwieraneProvider.notifier).usun(sciezka);
    }
    return super.otworzOstatni(l10n, teraz ?? sciezka);
  }
}
