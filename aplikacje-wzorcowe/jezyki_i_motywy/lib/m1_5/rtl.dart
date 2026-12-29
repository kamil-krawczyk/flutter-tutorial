import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import '../m1_2/dziennik.dart';
import '../m1_3/jezyk_formatow.dart';
import '../wspolne/aplikacja.dart';
import 'izolacja.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranRtl())));
}

/// Liczby zadań, które w arabskim dają wszystkie sześć form.
const liczbyPrzykladowe = [0, 1, 2, 3, 11, 100];

/// Nazwa projektu, która kończy się znakami bez kierunku.
const projektPrzykladowy = 'C++';

/// Ikony z polem matchTextDirection równym true i false.
const ikonyPrzykladowe = {
  'arrow_forward': Icons.arrow_forward,
  'send': Icons.send,
  'help': Icons.help,
  'logout': Icons.logout,
};

/// Dziennik w układzie, który odwraca się dla arabskiego.
class EkranRtl extends StatelessWidget {
  const EkranRtl({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final jezyk = context.jezykFormatow;
    final motyw = Theme.of(context);
    final naglowek = motyw.textTheme.titleSmall?.copyWith(
      color: motyw.colorScheme.primary,
    );
    final chwila = DateTime(2026, 12, 24);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.rtlTytul)),
      body: ListView(
        children: [
          _Naglowek(l10n.rtlSekcjaLiczbaMnoga, styl: naglowek),
          for (final liczba in liczbyPrzykladowe)
            _Zdarzenie(
              tekst: l10n.arbDodalZadania(
                izoluj(ala.imie),
                ala.rodzaj.name,
                liczba,
              ),
              licznik: NumberFormat.decimalPattern(jezyk).format(liczba),
            ),
          _Naglowek(l10n.rtlSekcjaUklad, styl: naglowek),
          // ❌ Odstęp fizyczny: z lewej także w arabskim.
          _Pasek(
            odstep: const EdgeInsets.only(left: 48),
            tekst: l10n.rtlFizyczny,
          ),
          _Pasek(
            odstep: const EdgeInsetsDirectional.only(start: 48),
            tekst: l10n.rtlLogiczny,
          ),
          _Naglowek(l10n.rtlSekcjaIkony, styl: naglowek),
          for (final MapEntry(key: nazwa, value: ikona)
              in ikonyPrzykladowe.entries)
            ListTile(
              leading: Icon(ikona),
              title: Text(nazwa),
              subtitle: Text(
                ikona.matchTextDirection ? l10n.rtlOdbita : l10n.rtlNieOdbita,
              ),
            ),
          _Naglowek(l10n.rtlSekcjaTekst, styl: naglowek),
          ListTile(
            // ❌ Plusy na końcu nazwy przyjmą kierunek zdania.
            title: Text(
              l10n.arbZamknalProjekt(
                ala.imie,
                ala.rodzaj.name,
                projektPrzykladowy,
              ),
            ),
            subtitle: Text(l10n.rtlBezIzolacji),
          ),
          ListTile(
            title: Text(
              l10n.arbZamknalProjekt(
                izoluj(ala.imie),
                ala.rodzaj.name,
                izoluj(projektPrzykladowy),
              ),
            ),
            subtitle: Text(l10n.rtlZIzolacja),
          ),
          _Naglowek(l10n.rtlSekcjaCyfry, styl: naglowek),
          for (final wariant in {jezyk, 'ar_EG'})
            ListTile(
              title: Text(
                '${NumberFormat.decimalPattern(wariant).format(1234567.89)}'
                ' · ${DateFormat.yMMMMd(wariant).format(chwila)}',
              ),
              subtitle: Text(wariant),
            ),
        ],
      ),
    );
  }
}

/// Zdarzenie: awatar z licznikiem w rogu, tekst i strzałka do szczegółów.
class _Zdarzenie extends StatelessWidget {
  const _Zdarzenie({required this.tekst, required this.licznik});

  final String tekst;
  final String licznik;

  @override
  Widget build(BuildContext context) {
    final kolory = Theme.of(context).colorScheme;
    return DecoratedBox(
      // Pasek przy początku wiersza: z lewej po polsku, z prawej po arabsku.
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(color: kolory.primary, width: 4),
        ),
      ),
      child: ListTile(
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(child: Text(ala.imie.characters.first)),
            PositionedDirectional(
              top: -4,
              end: -8,
              child: Badge(label: Text(licznik)),
            ),
          ],
        ),
        title: Text(tekst),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

/// Pasek z tekstem przesuniętym o [odstep]: porównanie left i start.
class _Pasek extends StatelessWidget {
  const _Pasek({required this.odstep, required this.tekst});

  final EdgeInsetsGeometry odstep;
  final String tekst;

  @override
  Widget build(BuildContext context) {
    final kolory = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ColoredBox(
        color: kolory.surfaceContainerHighest,
        child: Padding(
          padding: odstep,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(tekst),
            ),
          ),
        ),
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
      padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 4),
      child: Text(tekst, style: styl),
    );
  }
}
