import 'dart:convert';

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';
import 'statystyki.dart';

/// Pomiar (moduł 3.2): ile trwa liczenie statystyk dużego tekstu i jak
/// długo interfejs w tym czasie nie rysuje klatek.
void main() => runApp(
  const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranPomiaru())),
);

/// Duży tekst testowy: ten sam akapit (137 znaków) powtórzony [razy] razy.
String duzyTekst(int razy) =>
    ('Zażółć gęślą jaźń, a potem\tjeszcze raz.\n' * 3 + 'Koniec akapitu.\n\n') *
    razy;

typedef WynikPomiaru = ({Duration czas, Duration najdluzszaKlatka});

/// Mierzy czas [praca] i najdłuższą przerwę między klatkami w tym czasie.
Future<WynikPomiaru> zmierz(Future<Object?> Function() praca) async {
  final klatki = <Duration>[];
  // Ticker prosi o każdą klatkę i dostaje jej znacznik czasu.
  final ticker = Ticker(klatki.add)..start();
  await Future<void>.delayed(const Duration(milliseconds: 200));
  final stoper = Stopwatch()..start();
  await praca();
  final czas = stoper.elapsed;
  await Future<void>.delayed(const Duration(milliseconds: 200));
  ticker.dispose();
  var najdluzsza = Duration.zero;
  for (var i = 1; i < klatki.length; i++) {
    final przerwa = klatki[i] - klatki[i - 1];
    if (przerwa > najdluzsza) najdluzsza = przerwa;
  }
  return (czas: czas, najdluzszaKlatka: najdluzsza);
}

/// Warianty pomiaru: opis i praca do zmierzenia.
List<(String, Future<Object?> Function())> warianty(
  AppLocalizations l10n,
  String tekst,
) => [
  (l10n.ffiPomiarRegExp, () async => policzRegExp(tekst)),
  (l10n.ffiPomiarDart, () async => policzWDarcie(tekst)),
  (l10n.ffiPomiarC, () async => policzWC(tekst)),
  (l10n.ffiPomiarCWTle, () => policzWTle(tekst)),
];

class EkranPomiaru extends StatefulWidget {
  const EkranPomiaru({super.key});

  @override
  State<EkranPomiaru> createState() => _EkranPomiaruState();
}

class _EkranPomiaruState extends State<EkranPomiaru> {
  final _tekst = duzyTekst(100000);
  late final _megabajty = utf8.encode(_tekst).length ~/ 1000000;
  final _wyniki = <int, WynikPomiaru>{};
  var _trwa = false;

  @override
  void initState() {
    super.initState();
    // Pierwszy pomiar zaraz po pierwszej klatce.
    WidgetsBinding.instance.addPostFrameCallback((_) => _zmierzWszystko());
  }

  Future<void> _zmierzWszystko() async {
    setState(() {
      _trwa = true;
      _wyniki.clear();
    });
    final lista = warianty(context.l10n, _tekst);
    for (var i = 0; i < lista.length; i++) {
      final wynik = await zmierz(lista[i].$2);
      if (!mounted) return;
      setState(() => _wyniki[i] = wynik);
    }
    setState(() => _trwa = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final lista = warianty(l10n, _tekst);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.ffiPomiarTytul(_megabajty))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Animacja, która staje, gdy wątek UI jest zajęty.
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 16),
          for (var i = 0; i < lista.length; i++)
            ListTile(
              title: Text(lista[i].$1),
              subtitle: Text(switch (_wyniki[i]) {
                final wynik? => l10n.ffiPomiarWynik(
                  wynik.czas.inMilliseconds,
                  wynik.najdluzszaKlatka.inMilliseconds,
                ),
                null => '',
              }),
            ),
          const SizedBox(height: 16),
          Center(
            child: FilledButton(
              onPressed: _trwa ? null : _zmierzWszystko,
              child: Text(l10n.ffiPomiarPonow),
            ),
          ),
        ],
      ),
    );
  }
}
