import '../m1_7/generator_pseudo.dart';

/// Czy MessageFormat sformatuje argument tak samo jak gen-l10n: tekst
/// albo liczba całkowita bez formatu lub z formatem decimalPattern.
bool argumentZdalny(String typ, Object? format) =>
    typ == 'String' ||
    (typ == 'int' && (format == null || format == 'decimalPattern'));

/// Kod klasy ZdalneLokalizacje i mapy parametryTekstow dla składowych
/// z [zrodlo] (wygenerowany app_localizations.dart). Formaty argumentów
/// bierze z [szablon] (szablon ARB po jsonDecode).
String generujZdalne(String zrodlo, Map<String, Object?> szablon) {
  final parametry = StringBuffer();
  final metody = StringBuffer();
  for (final s in skladowe(zrodlo)) {
    // „String kto, int liczba” → [[String, kto], [int, liczba]].
    final argumenty = [
      for (final p in (s.parametry ?? '').split(','))
        if (p.trim().isNotEmpty) p.trim().split(RegExp(r'\s+')),
    ];
    final metadane = szablon['@${s.nazwa}'] as Map<String, Object?>?;
    final placeholdery = metadane?['placeholders'] as Map<String, Object?>?;
    final zdalny = argumenty.every((a) {
      final opis = placeholdery?[a.last] as Map<String, Object?>?;
      return argumentZdalny(a.first, opis?['format']);
    });
    final nazwy = argumenty.map((a) => a.last).join(', ');
    final wbudowany = s.parametry == null
        ? 'baza.${s.nazwa}'
        : 'baza.${s.nazwa}($nazwy)';
    final naglowek = s.parametry == null
        ? 'String get ${s.nazwa}'
        : 'String ${s.nazwa}(${s.parametry!.trim()})';
    if (zdalny) {
      final lista = argumenty.map((a) => "'${a.last}'").join(', ');
      parametry.writeln("  '${s.nazwa}': [$lista],");
      final mapa = argumenty.isEmpty
          ? 'const {}'
          : '{${argumenty.map((a) => "'${a.last}': ${a.last}").join(', ')}}';
      metody.writeln(
        '\n  @override\n  $naglowek =>\n'
        "      paczka.tekst('${s.nazwa}', $mapa) ?? $wbudowany;",
      );
    } else {
      // Daty, liczby ułamkowe, kwoty: tylko tekst wbudowany.
      metody.writeln('\n  @override\n  $naglowek => $wbudowany;');
    }
  }
  return '''
// Wygenerowane przez tool/generuj_pseudo.dart. Nie edytuj ręcznie.
// dart format off
import '../l10n/app_localizations.dart';
import 'paczka_tekstow.dart';

/// Klucze, które może nadpisać serwer, i ich argumenty.
const parametryTekstow = <String, List<String>>{
$parametry};

/// Teksty z [paczka], a gdy ich tam nie ma, z [baza].
class ZdalneLokalizacje extends AppLocalizations {
  ZdalneLokalizacje(this.baza, this.paczka) : super(baza.localeName);

  final AppLocalizations baza;
  final PaczkaTekstow paczka;
$metody}
''';
}
