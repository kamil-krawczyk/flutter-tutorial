import 'dart:convert';
import 'dart:typed_data';

/// Tekst pliku po odczycie: końce linii zamienione na '\n' i koniec linii,
/// którego używał plik.
typedef TekstPliku = ({String tekst, String koniecLinii});

/// Dekoduje bajty pliku jako UTF-8 (BOM na początku pomija utf8.decode)
/// i zamienia '\r\n' na '\n'. Rzuca [FormatException], gdy bajty nie są
/// poprawnym UTF-8.
TekstPliku odczytajTekst(Uint8List bajty) {
  final tekst = utf8.decode(bajty);
  if (!tekst.contains('\r\n')) return (tekst: tekst, koniecLinii: '\n');
  return (tekst: tekst.replaceAll('\r\n', '\n'), koniecLinii: '\r\n');
}

/// Zamienia tekst z edytora na bajty pliku (UTF-8 bez BOM) z końcem linii
/// [koniecLinii].
Uint8List zakodujTekst(String tekst, String koniecLinii) => utf8.encode(
  koniecLinii == '\n' ? tekst : tekst.replaceAll('\n', koniecLinii),
);
