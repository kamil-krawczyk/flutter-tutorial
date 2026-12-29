import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/l10n/app_localizations.dart';
import 'package:pulpit/m1_1/preferencje.dart';
import 'package:pulpit/m1_2/notatnik.dart';
import 'package:pulpit/m2_1/cwiczenie_konce.dart';
import 'package:pulpit/m2_1/cwiczenie_katalog.dart';
import 'package:pulpit/m2_1/ostatnie.dart';
import 'package:pulpit/m2_1/tekst_pliku.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'atrapa_okien.dart';

final l10n = lookupAppLocalizations(const Locale('en'));

void main() {
  test('ćwiczenie 1: \\r, \\r\\n i \\n wracają na dysk bez zmian', () {
    for (final koniec in ['\n', '\r\n', '\r']) {
      final bajty = utf8.encode('a${koniec}b$koniec');
      final plik = odczytajTekstCR(bajty);
      expect(plik.tekst, 'a\nb\n');
      expect(plik.koniecLinii, koniec);
      expect(zakodujTekst(plik.tekst, plik.koniecLinii), bajty);
    }
  });

  testWidgets('ćwiczenie 3: Otwórz katalog otwiera jego notatki', (
    tester,
  ) async {
    final katalog = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('katalog'),
    ))!;
    addTearDown(() => katalog.deleteSync(recursive: true));
    await tester.runAsync(() async {
      await File('${katalog.path}/b.md').writeAsString('# B');
      await File('${katalog.path}/a.txt').writeAsString('A');
      await File('${katalog.path}/obraz.png').writeAsBytes([0x89]);
      await File('${katalog.path}/zly.txt').writeAsBytes([0xff, 0xfe]);
    });
    final okna = atrapaOkien(katalog.path);
    final preferencje = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {OstatnioOtwierane.klucz},
      ),
    );
    late WidgetRef ref;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [preferencjeProvider.overrideWithValue(preferencje)],
        child: Consumer(
          builder: (context, r, _) {
            ref = r;
            // Notatnik żyje, dopóki ktoś go obserwuje (jak ekran w aplikacji).
            r.watch(notatnikProvider);
            return const SizedBox();
          },
        ),
      ),
    );

    final pominiete = await tester.runAsync(() => otworzKatalog(ref, l10n));
    expect(okna.pytania.single.metoda, 'getDirectoryPath');
    expect(okna.pytania.single.przycisk, 'Open');
    expect(pominiete, ['zly.txt']);
    expect(
      [for (final n in ref.read(notatnikProvider).notatki) n.tekst],
      ['', 'A', '# B'],
    );
  });
}
