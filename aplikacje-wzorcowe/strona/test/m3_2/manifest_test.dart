@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/l10n/app_localizations.dart';
import 'package:strona/wspolne/motyw.dart';

import '../m3_1/ladowanie_test.dart' show css;

void main() {
  final manifest = jsonDecode(
    File('web/manifest.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final html = File('web/index.html').readAsStringSync();

  test('nazwa i opis to teksty z ARB w języku manifestu', () async {
    final l10n = await AppLocalizations.delegate.load(
      Locale(manifest['lang'] as String),
    );
    expect(manifest['name'], l10n.tytulAplikacji);
    expect(manifest['short_name'], l10n.tytulAplikacji);
    expect(manifest['description'], l10n.pwaOpis);
    expect(html, contains('<title>${l10n.tytulAplikacji}</title>'));
    expect(
      html,
      contains('<meta name="description" content="${l10n.pwaOpis}">'),
    );
  });

  test('kolory manifestu i paska tytułu to surface z motywu', () {
    final jasny = css(motyw(Brightness.light).colorScheme.surface);
    final ciemny = css(motyw(Brightness.dark).colorScheme.surface);
    expect(manifest['background_color'], jasny);
    expect(manifest['theme_color'], jasny);
    final paski = RegExp(
      r'<meta name="theme-color" content="(#\w{6})" '
      r'media="\(prefers-color-scheme: (\w+)\)">',
    ).allMatches(html).map((m) => (m[2], m[1])).toList();
    expect(paski, [('light', jasny), ('dark', ciemny)]);
  });

  test('ikona do instalacji: zwykła, co najmniej 144 px, plik istnieje', () {
    final ikony = (manifest['icons'] as List).cast<Map<String, dynamic>>();
    final zwykle = ikony.where((i) => i['purpose'] == null);
    expect(
      zwykle.map((i) => int.parse((i['sizes'] as String).split('x').first)),
      contains(greaterThanOrEqualTo(144)),
    );
    for (final ikona in ikony) {
      expect(File('web/${ikona['src']}').existsSync(), isTrue);
    }
  });
}
