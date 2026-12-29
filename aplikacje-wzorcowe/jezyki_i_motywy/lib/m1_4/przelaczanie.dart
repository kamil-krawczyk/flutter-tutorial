import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../m1_2/dziennik.dart';
import '../m1_3/jezyk_formatow.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/wybor_jezyka.dart';
import 'aplikacja_jezyka.dart';
import 'jezyk.dart';
import 'preferencje.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Jeden odczyt przed runApp, potem już tylko pamięć podręczna.
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {WybranyJezyk.klucz},
    ),
  );
  runApp(
    ProviderScope(
      overrides: [preferencjeProvider.overrideWithValue(preferencje)],
      child: const AplikacjaJezyka(ekran: EkranJezyka()),
    ),
  );
}

/// Wybór języka: „jak w systemie” albo konkretny, zmiana w locie.
class EkranJezyka extends ConsumerWidget {
  const EkranJezyka({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final wybor = ref.watch(wybranyJezykProvider);
    final systemowe = ref.watch(jezykiSystemuProvider);
    const obslugiwane = AppLocalizations.supportedLocales;
    // Co dałby system, gdyby użytkownik wybrał „jak w systemie”.
    final zSystemu =
        wybierzJezyk(systemowe, obslugiwane) ??
        basicLocaleListResolution(systemowe, obslugiwane);
    final aktualny = Localizations.localeOf(context);
    final motyw = Theme.of(context);
    final naglowek = motyw.textTheme.titleSmall?.copyWith(
      color: motyw.colorScheme.primary,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.przelaczTytul)),
      body: ListView(
        children: [
          RadioGroup<String?>(
            groupValue: wybor,
            onChanged: (kod) =>
                ref.read(wybranyJezykProvider.notifier).ustaw(kod),
            child: Column(
              children: [
                RadioListTile<String?>(
                  value: null,
                  title: Text(l10n.przelaczJakWSystemie),
                  subtitle: Text(
                    l10n.przelaczTeraz(
                      lookupAppLocalizations(zSystemu).przelaczNazwaJezyka,
                    ),
                  ),
                ),
                for (final jezyk in obslugiwane)
                  RadioListTile<String?>(
                    value: jezyk.languageCode,
                    // Nazwa w tym języku i w bieżącym: „English”, „angielski”.
                    title: Text(
                      lookupAppLocalizations(jezyk).przelaczNazwaJezyka,
                    ),
                    subtitle: Text(l10n.przelaczJezyk(jezyk.languageCode)),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(labelText: l10n.przelaczNotatka),
            ),
          ),
          _Naglowek(l10n.przelaczPodglad, styl: naglowek),
          for (final jezyk in obslugiwane)
            if (jezyk.languageCode != aktualny.languageCode)
              Localizations.override(
                context: context,
                locale: jezyk,
                child: const _Probka(),
              ),
          _Naglowek(l10n.przelaczSekcjaStan, styl: naglowek),
          _Wiersz(
            l10n.przelaczJezykiSystemu,
            systemowe.map((jezyk) => jezyk.toLanguageTag()).join(', '),
          ),
          _Wiersz(l10n.przelaczWybrany, aktualny.toLanguageTag()),
          _Wiersz(l10n.przelaczIntl, '${Intl.defaultLocale}'),
        ],
      ),
    );
  }
}

/// Przykładowe zdarzenie z dziennika w języku najbliższego Localizations.
class _Probka extends StatelessWidget {
  const _Probka();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListTile(
      title: Text(l10n.arbDodalZadania(ala.imie, ala.rodzaj.name, 3)),
      subtitle: Text(
        DateFormat.yMMMMEEEEd(context.jezykFormatow)
            .format(DateTime(2026, 12, 24)),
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
