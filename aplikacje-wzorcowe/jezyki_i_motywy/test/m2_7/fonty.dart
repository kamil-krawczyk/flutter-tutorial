import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Ładuje prawdziwe kroje w miejsce czcionki testowej: Roboto (domyślna
/// rodzina motywu na Androidzie, czyli w testach), Noto Sans Arabic
/// i ikony Material. Pliki fontów leżą w test/fonty razem z licencjami.
Future<void> wczytajFonty() async {
  await _wczytaj('Roboto', ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold']);
  await _wczytaj('Noto Sans Arabic', [
    'NotoSansArabic-Regular',
    'NotoSansArabic-Medium',
    'NotoSansArabic-Bold',
  ]);
  // Ikony Material są w zasobach każdej aplikacji z uses-material-design.
  final ikony = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await ikony.load();
}

Future<void> _wczytaj(String rodzina, List<String> pliki) async {
  final ladowanie = FontLoader(rodzina);
  for (final plik in pliki) {
    final bajty = File('test/fonty/$plik.ttf').readAsBytesSync();
    ladowanie.addFont(Future.value(ByteData.sublistView(bajty)));
  }
  await ladowanie.load();
}

/// Motyw, w którym znaki spoza Roboto (pismo arabskie) biorą się z Noto.
/// Test nie szuka zapasowych krojów sam: bez listy byłyby puste prostokąty.
ThemeData zFontamiTestu(ThemeData motyw) => motyw.copyWith(
  textTheme: motyw.textTheme.apply(
    fontFamilyFallback: const ['Noto Sans Arabic'],
  ),
);
