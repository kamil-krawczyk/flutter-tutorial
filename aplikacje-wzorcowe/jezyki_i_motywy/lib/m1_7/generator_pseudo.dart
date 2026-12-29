/// Składowa klasy AppLocalizations: getter albo metoda z parametrami.
typedef Skladowa = ({String nazwa, String? parametry});

/// Wyszukuje teksty w wygenerowanym pliku app_localizations.dart:
/// `String get klucz;` i `String klucz(typ a, typ b);`.
List<Skladowa> skladowe(String zrodlo) => [
  for (final m in RegExp(
    r'^  String (get )?(\w+)(?:\(([^)]*)\))?;',
    multiLine: true,
  ).allMatches(zrodlo))
    (nazwa: m.group(2)!, parametry: m.group(3)),
];

/// Kod klasy PseudoLokalizacje dla składowych z [zrodlo].
String generujPseudo(String zrodlo) {
  final kod = StringBuffer('''
// Wygenerowane przez tool/generuj_pseudo.dart. Nie edytuj ręcznie.
import '../l10n/app_localizations.dart';
import 'pseudo.dart';

/// Teksty z [baza] po pseudolokalizacji.
class PseudoLokalizacje extends AppLocalizations {
  PseudoLokalizacje(this.baza) : super(baza.localeName);

  final AppLocalizations baza;
''');
  for (final s in skladowe(zrodlo)) {
    final parametry = s.parametry;
    final String naglowek, wywolanie;
    if (parametry == null) {
      naglowek = '  String get ${s.nazwa} =>';
      wywolanie = 'pseudo(baza.${s.nazwa});';
    } else {
      // „String kto, int liczba” → „kto, liczba”.
      final argumenty = parametry
          .split(',')
          .map((p) => p.trim().split(RegExp(r'\s+')).last)
          .where((a) => a.isNotEmpty)
          .join(', ');
      naglowek = '  String ${s.nazwa}(${parametry.trim()}) =>';
      wywolanie = 'pseudo(baza.${s.nazwa}($argumenty));';
    }
    // Tak jak dart format: w jednej linii, gdy mieści się w 80 znakach.
    final linia = '$naglowek $wywolanie';
    kod
      ..writeln()
      ..writeln('  @override')
      ..writeln(linia.length <= 80 ? linia : '$naglowek\n      $wywolanie');
  }
  kod.writeln('}');
  return kod.toString();
}
