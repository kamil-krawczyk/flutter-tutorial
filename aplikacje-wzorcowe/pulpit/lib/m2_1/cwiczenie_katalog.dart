import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../m1_5/pliki.dart' show rozszerzeniaNotatek;
import 'pliki_notatnika.dart';

/// Plik > Otwórz katalog…: otwiera jako notatki pliki .txt i .md
/// z katalogu wybranego w oknie dialogowym (bez podkatalogów). Pliki,
/// których nie da się otworzyć, pomija i zwraca ich nazwy.
Future<List<String>> otworzKatalog(WidgetRef ref, AppLocalizations l10n) async {
  final katalog = await getDirectoryPath(
    confirmButtonText: l10n.plikiPrzyciskOtworz,
  );
  if (katalog == null) return const []; // Anuluj
  final wpisy = await Directory(katalog).list().toList();
  final sciezki = [
    for (final wpis in wpisy)
      if (wpis is File &&
          rozszerzeniaNotatek.any(wpis.path.toLowerCase().endsWith))
        wpis.path,
  ]..sort();
  final pominiete = <String>[];
  for (final sciezka in sciezki) {
    try {
      await ref.read(plikiNotatnikaProvider).wczytaj(sciezka);
    } on BladPliku {
      pominiete.add(nazwaPliku(sciezka));
    }
  }
  return pominiete;
}
