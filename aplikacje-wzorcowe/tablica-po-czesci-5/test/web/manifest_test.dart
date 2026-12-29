@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/l10n/app_localizations.dart';
import 'package:tablica/wspolne/motyw.dart';

/// Kolor jako `#rrggbb`, tak jak w CSS i w manifest.json (web 3.1).
String css(Color kolor) =>
    '#${(kolor.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0')}';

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
    expect(manifest['description'], l10n.webOpis);
    expect(html, contains('<title>${l10n.tytulAplikacji}</title>'));
    expect(
      html,
      contains('<meta name="description" content="${l10n.webOpis}">'),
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
}
