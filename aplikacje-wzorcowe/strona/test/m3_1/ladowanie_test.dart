@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/l10n/app_localizations.dart';
import 'package:strona/wspolne/motyw.dart';

/// Kolor jako #rrggbb, tak jak w CSS.
String css(Color kolor) =>
    '#${(kolor.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

void main() {
  // flutter test uruchamia testy w katalogu projektu.
  final html = File('web/index.html').readAsStringSync();

  test('kolory ekranu ładowania to barwy motywu', () {
    final bloki = RegExp(
      r':root \{ --tlo: (#\w{6}); --akcent: (#\w{6}); --tekst: (#\w{6}); \}',
    ).allMatches(html).toList();
    expect(bloki, hasLength(2), reason: 'blok jasny i ciemny');
    for (final (i, jasnosc) in [Brightness.light, Brightness.dark].indexed) {
      final barwy = motyw(jasnosc).colorScheme;
      expect(
        [bloki[i][1], bloki[i][2], bloki[i][3]],
        [css(barwy.surface), css(barwy.primary), css(barwy.onSurfaceVariant)],
        reason: '$jasnosc',
      );
    }
  });

  test('teksty ekranu ładowania to teksty z ARB', () async {
    final json = RegExp(
      r'<script type="application/json" id="teksty-ladowania">(.*?)</script>',
      dotAll: true,
    ).firstMatch(html)![1]!;
    final teksty = jsonDecode(json) as Map<String, dynamic>;
    expect(teksty.keys, ['pl', 'en']);
    for (final jezyk in teksty.keys) {
      final l10n = await AppLocalizations.delegate.load(Locale(jezyk));
      expect(teksty[jezyk], {
        'pobieranie': l10n.rozmiarLadowaniePobieranie,
        'start': l10n.rozmiarLadowanieStart,
      }, reason: jezyk);
    }
  });
}
