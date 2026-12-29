import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranDziennika())),
  );
}

/// Rodzaj gramatyczny autora. Nazwy wartości to klucze `select` w ARB.
enum Rodzaj { zenski, meski, nieznany }

/// Autor zdarzenia w dzienniku.
typedef Autor = ({String imie, Rodzaj rodzaj});

const Autor ala = (imie: 'Ala', rodzaj: Rodzaj.zenski);
const Autor olek = (imie: 'Olek', rodzaj: Rodzaj.meski);

/// Autor, którego konto usunięto: imienia już nie znamy.
const Autor usuniety = (imie: '', rodzaj: Rodzaj.nieznany);

/// Godziny pracy pokazane w dzienniku: całe i ułamkowe.
const godzinyPrzykladowe = [1, 1.5, 2, 5];

/// Dziennik zdarzeń zespołu: select, plural i parametry z formatem.
class EkranDziennika extends StatelessWidget {
  const EkranDziennika({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final motyw = Theme.of(context);
    // Nagłówki sekcji: styl i kolor z motywu, nie z kodu.
    final naglowek = motyw.textTheme.titleSmall?.copyWith(
      color: motyw.colorScheme.primary,
    );
    final zdarzenia = [
      l10n.arbDodalZadania(ala.imie, ala.rodzaj.name, 3),
      l10n.arbDodalZadania(olek.imie, olek.rodzaj.name, 1),
      l10n.arbDodalZadania(usuniety.imie, usuniety.rodzaj.name, 5),
      l10n.arbZamknalProjekt(ala.imie, ala.rodzaj.name, 'Strona'),
      l10n.arbZamknalProjekt(olek.imie, olek.rodzaj.name, 'Aplikacja'),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.arbTytul)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _Naglowek(l10n.arbSekcjaZdarzenia, styl: naglowek),
          for (final zdarzenie in zdarzenia) ListTile(title: Text(zdarzenie)),
          _Naglowek(l10n.arbSekcjaCzas, styl: naglowek),
          for (final godziny in godzinyPrzykladowe)
            ListTile(title: Text(l10n.arbCzasPracy(godziny))),
          _Naglowek(l10n.arbSekcjaProjekt, styl: naglowek),
          ListTile(
            title: Text(l10n.arbOstatniaZmiana(DateTime(2026, 12, 24, 15, 30))),
          ),
          ListTile(title: Text(l10n.arbBudzet(1250000))),
        ],
      ),
    );
  }
}

class _Naglowek extends StatelessWidget {
  const _Naglowek(this.tekst, {required this.styl});

  final String tekst;
  final TextStyle? styl;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(tekst, style: styl),
    );
  }
}
