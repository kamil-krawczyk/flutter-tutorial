import 'dart:convert';
import 'dart:typed_data';

import 'tekst_pliku.dart';

/// Jak odczytajTekst, ale rozpoznaje też samo '\r' (stary Mac OS).
TekstPliku odczytajTekstCR(Uint8List bajty) {
  final tekst = utf8.decode(bajty);
  // Kolejność ma znaczenie: najpierw para '\r\n', potem samo '\r'.
  for (final koniec in ['\r\n', '\r']) {
    if (tekst.contains(koniec)) {
      return (tekst: tekst.replaceAll(koniec, '\n'), koniecLinii: koniec);
    }
  }
  return (tekst: tekst, koniecLinii: '\n');
}
