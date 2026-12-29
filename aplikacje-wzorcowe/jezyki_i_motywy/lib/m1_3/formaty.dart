import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'czas_wzgledny.dart';
import 'jezyk_formatow.dart';
import 'sortowanie.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranFormatow())),
  );
}

/// Stała „teraz”, żeby zrzut i testy dawały zawsze ten sam wynik.
/// W aplikacji byłoby to DateTime.now().
final teraz = DateTime(2026, 12, 24, 15, 30);

/// Godzina zdarzenia, tak jak przysyła ją serwer: w UTC.
final zSerwera = DateTime.utc(2026, 12, 24, 14, 30);

/// Chwile zdarzeń z dziennika, od najnowszej.
final chwilePrzykladowe = [
  teraz.subtract(const Duration(seconds: 30)),
  teraz.subtract(const Duration(minutes: 5)),
  teraz.subtract(const Duration(hours: 2)),
  DateTime(2026, 12, 23, 18),
  DateTime(2026, 12, 21, 9, 15),
  DateTime(2026, 12, 10, 12),
];

/// Imiona do sortowania: polskie litery na początku imion.
const imionaPrzykladowe = [
  'Zenon',
  'Łucja',
  'Ścibor',
  'Anna',
  'Żaneta',
  'Szymon',
  'Lena',
];

/// Napisy, na których toUpperCase pokazuje swoje granice.
const doWielkichLiter = ['Łódź', 'straße', 'istanbul'];

/// Formaty dat, liczb i tekstu w języku wybranym przez Fluttera.
class EkranFormatow extends StatelessWidget {
  const EkranFormatow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final jezyk = context.jezykFormatow;
    final motyw = Theme.of(context);
    final naglowek = motyw.textTheme.titleSmall?.copyWith(
      color: motyw.colorScheme.primary,
    );
    final godzinaMaterial = TimeOfDay.fromDateTime(teraz).format(context);
    final miesiac = toBeginningOfSentenceCase(
      DateFormat.yMMMM(jezyk).format(teraz),
      jezyk,
    );
    final posortowanePoKodach = [...imionaPrzykladowe]..sort();
    final posortowanePoPolsku = [...imionaPrzykladowe]..sort(porownajPoPolsku);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.formatyTytul)),
      body: ListView(
        children: [
          _Naglowek(l10n.formatySekcjaDaty, styl: naglowek),
          _Wiersz(
            l10n.formatyDataPelna,
            DateFormat.yMMMMEEEEd(jezyk).format(teraz),
          ),
          _Wiersz(l10n.formatyDataKrotka, DateFormat.yMd(jezyk).format(teraz)),
          _Wiersz(l10n.formatyMiesiac, miesiac),
          _Wiersz(l10n.formatyGodzinaIntl, DateFormat.jm(jezyk).format(teraz)),
          _Wiersz(l10n.formatyGodzinaMaterial, godzinaMaterial),
          // ❌ DateFormat formatuje pola DateTime tak, jak są: tu w UTC.
          _Wiersz(
            l10n.formatyUtcBezZmiany,
            DateFormat.Hm(jezyk).format(zSerwera),
          ),
          _Wiersz(
            l10n.formatyUtcLokalnie,
            DateFormat.Hm(jezyk).format(zSerwera.toLocal()),
          ),
          _Naglowek(l10n.formatySekcjaKiedy, styl: naglowek),
          for (final chwila in chwilePrzykladowe)
            _Wiersz(
              DateFormat.yMMMd(jezyk).add_jm().format(chwila),
              czasWzgledny(chwila, teraz, l10n, jezyk),
            ),
          _Naglowek(l10n.formatySekcjaLiczby, styl: naglowek),
          _Wiersz(
            l10n.formatyLiczba,
            NumberFormat.decimalPattern(jezyk).format(1234567.891),
          ),
          _Wiersz(
            l10n.formatyProcent,
            NumberFormat.percentPattern(jezyk).format(0.256),
          ),
          // Kwoty trzymaj w groszach (int), dziel dopiero do wyświetlenia.
          _Wiersz(
            l10n.formatyKwotaPln,
            NumberFormat.currency(
              locale: jezyk,
              name: 'PLN',
            ).format(123450 / 100),
          ),
          _Wiersz(
            l10n.formatyKwotaEur,
            NumberFormat.simpleCurrency(
              locale: jezyk,
              name: 'EUR',
            ).format(123450 / 100),
          ),
          _Wiersz(
            l10n.formatyKompakt,
            NumberFormat.compactSimpleCurrency(
              locale: jezyk,
              name: 'PLN',
            ).format(1250000),
          ),
          _Naglowek(l10n.formatySekcjaTekst, styl: naglowek),
          _Wiersz(l10n.formatySortowanieKod, posortowanePoKodach.join(', ')),
          _Wiersz(
            l10n.formatySortowaniePolskie,
            posortowanePoPolsku.join(', '),
          ),
          _Wiersz(
            l10n.formatyWielkie,
            doWielkichLiter.map((slowo) => slowo.toUpperCase()).join(', '),
          ),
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

class _Wiersz extends StatelessWidget {
  const _Wiersz(this.etykieta, this.wartosc);

  final String etykieta;
  final String wartosc;

  @override
  Widget build(BuildContext context) {
    return ListTile(title: Text(wartosc), subtitle: Text(etykieta));
  }
}
