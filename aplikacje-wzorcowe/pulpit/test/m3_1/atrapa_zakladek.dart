// plik: test/m3_1/atrapa_zakladek.dart
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulpit/l10n/app_localizations.dart';
import 'package:pulpit/m1_1/preferencje.dart';
import 'package:pulpit/m2_1/ostatnie.dart';
import 'package:pulpit/m2_1/pliki_notatnika.dart';
import 'package:pulpit/m3_1/zakladki.dart';
import 'package:pulpit/m3_1/zakladki_api.g.dart';
import 'package:shared_preferences/shared_preferences.dart';

final l10n = lookupAppLocalizations(const Locale('en'));

/// Strona natywna zakładek w teście: zakładką są bajty ścieżki.
class AtrapaZakladek extends ZakladkiApi {
  AtrapaZakladek({this.linux = false, this.przeniesiony});

  /// Jak Linux: zakładek nie ma.
  final bool linux;

  /// Nowa ścieżka pliku, jeśli został przeniesiony.
  final String? przeniesiony;

  /// Pliki, dla których utworzono zakładkę.
  final utworzone = <String>[];

  @override
  Future<Uint8List?> utworz(String sciezka) async {
    if (linux) return null;
    utworzone.add(sciezka);
    return utf8.encode(sciezka);
  }

  @override
  Future<OtwartaZakladka> otworz(Uint8List zakladka) async => OtwartaZakladka(
    sciezka: przeniesiony ?? utf8.decode(zakladka),
    nieaktualna: przeniesiony != null,
  );
}

/// Jedno „uruchomienie” notatnika z zakładkami.
Future<ProviderContainer> kontenerZakladek(ZakladkiApi api) async {
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {OstatnioOtwierane.klucz, ZakladkiPlikow.klucz},
    ),
  );
  return ProviderContainer.test(
    overrides: [
      preferencjeProvider.overrideWithValue(preferencje),
      zakladkiApiProvider.overrideWithValue(api),
      plikiNotatnikaProvider.overrideWith(PlikiZZakladkami.new),
    ],
  );
}
