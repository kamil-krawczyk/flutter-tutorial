import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/ui/ustawienia/ustawienia.dart';

/// Ładuje prawdziwe kroje w miejsce czcionki testowej (moduł 2.7):
/// Roboto, Noto Sans Arabic i ikony Material. Pliki fontów leżą
/// w test/fonty razem z licencjami.
Future<void> wczytajFonty() async {
  await _wczytaj('Roboto', ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold']);
  await _wczytaj('Noto Sans Arabic', [
    'NotoSansArabic-Regular',
    'NotoSansArabic-Medium',
    'NotoSansArabic-Bold',
  ]);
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

/// Motywy aplikacji, w których znaki spoza Roboto (pismo arabskie)
/// biorą się z Noto: test nie szuka zapasowych krojów sam.
Motywy zFontamiTestu(Motywy m) {
  ThemeData zFontami(ThemeData motyw) => motyw.copyWith(
    textTheme: motyw.textTheme.apply(
      fontFamilyFallback: const ['Noto Sans Arabic'],
    ),
  );
  return (
    jasny: zFontami(m.jasny),
    ciemny: zFontami(m.ciemny),
    kontrastowyJasny: zFontami(m.kontrastowyJasny),
    kontrastowyCiemny: zFontami(m.kontrastowyCiemny),
  );
}
