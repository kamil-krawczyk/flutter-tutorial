import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_3/jezyk_formatow.dart';
import '../m1_4/jezyk.dart';
import '../m1_4/preferencje.dart';
import '../m2_2/statusy.dart';
import '../m2_3/tryb_motywu.dart';
import '../m2_4/wybrany_akcent.dart';
import '../m2_5/wybrana_skorka.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';
import 'aplikacja_dostepnosci.dart';
import 'ustawienia_dostepnosci.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {
        WybranyJezyk.klucz,
        WybranyMotyw.klucz,
        ...WybranyAkcent.klucze,
        WybranaSkorka.klucz,
        SkorkaZAdresu.klucz,
        ...UstawieniaDostepnosci.klucze,
      },
    ),
  );
  final wbudowane = await wczytajWbudowane(rootBundle);
  runApp(
    ProviderScope(
      overrides: [
        preferencjeProvider.overrideWithValue(preferencje),
        wbudowaneSkorkiProvider.overrideWithValue(wbudowane),
      ],
      child: const AplikacjaDostepnosci(ekran: EkranDostepnosci()),
    ),
  );
}

/// Ustawienia wyglądu dla dostępności i podgląd.
class EkranDostepnosci extends ConsumerWidget {
  const EkranDostepnosci({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    final tekst = Theme.of(context).textTheme;
    final ustawienia = ref.watch(ustawieniaDostepnosciProvider);
    UstawieniaDostepnosci zmien() =>
        ref.read(ustawieniaDostepnosciProvider.notifier);
    final procent = NumberFormat.percentPattern(context.jezykFormatow);
    String takNie(bool wartosc) =>
        l10n.dostepnoscTakNie(wartosc ? 'tak' : 'nie');
    // Co zgłasza system (przed zmianami ramy) i czego używa aplikacja.
    final system = View.of(context).platformDispatcher;
    final aplikacja = MediaQuery.of(context);
    final odstep = SizedBox(height: wymiary.odstepDuzy);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.dostepnoscTytul)),
      body: ListView(
        padding: EdgeInsets.all(wymiary.odstepDuzy),
        children: [
          Text(l10n.dostepnoscRozmiarTekstu, style: tekst.titleMedium),
          RadioGroup<double?>(
            groupValue: ustawienia.skalaTekstu,
            onChanged: (skala) => zmien().ustawSkale(skala),
            child: Column(
              children: [
                for (final skala in skaleTekstu)
                  RadioListTile<double?>(
                    contentPadding: EdgeInsets.zero,
                    value: skala,
                    title: Text(switch (skala) {
                      null => l10n.dostepnoscJakWSystemie,
                      final s => procent.format(s),
                    }),
                  ),
              ],
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.dostepnoscWysokiKontrast),
            subtitle: Text(l10n.dostepnoscWysokiKontrastOpis),
            value: ustawienia.wysokiKontrast,
            onChanged: (wlaczony) => zmien().ustawKontrast(wlaczony),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.dostepnoscPogrubienie),
            value: ustawienia.pogrubienie,
            onChanged: (wlaczone) => zmien().ustawPogrubienie(wlaczone),
          ),
          odstep,
          Text(l10n.dostepnoscStan, style: tekst.titleMedium),
          for (final (nazwa, wSystemie, wAplikacji) in [
            (
              l10n.dostepnoscRozmiarTekstu,
              procent.format(system.textScaleFactor),
              // TextScaler nie musi być liniowy: pytamy o skalę 100 pikseli.
              procent.format(aplikacja.textScaler.scale(100) / 100),
            ),
            (
              l10n.dostepnoscWysokiKontrast,
              takNie(system.accessibilityFeatures.highContrast),
              takNie(aplikacja.highContrast),
            ),
            (
              l10n.dostepnoscPogrubienie,
              takNie(system.accessibilityFeatures.boldText),
              takNie(aplikacja.boldText),
            ),
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(nazwa),
              subtitle: Text(l10n.dostepnoscPorownanie(wSystemie, wAplikacji)),
            ),
          odstep,
          Text(l10n.dostepnoscPodglad, style: tekst.titleMedium),
          SizedBox(height: wymiary.odstepSredni),
          Wrap(
            spacing: wymiary.odstepSredni,
            runSpacing: wymiary.odstepSredni,
            children: [
              FilledButton(onPressed: () {}, child: Text(l10n.anatomiaZapisz)),
              FilledButton.tonal(
                onPressed: () {},
                child: Text(l10n.anatomiaSzkic),
              ),
              OutlinedButton(
                onPressed: () {},
                child: Text(l10n.anatomiaAnuluj),
              ),
            ],
          ),
          SizedBox(height: wymiary.odstepSredni),
          Wrap(
            spacing: wymiary.odstepSredni,
            runSpacing: wymiary.odstepSredni,
            children: [
              for (final projekt in projektyPrzykladowe)
                KafelekPostepu(projekt),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kafelek projektu: koło postępu z liczbą ukończonych zadań, nazwa
/// i opis. Wysokość zależy od treści, więc tekst może rosnąć.
class KafelekPostepu extends StatelessWidget {
  const KafelekPostepu(this.projekt, {super.key});

  final Projekt projekt;

  @override
  Widget build(BuildContext context) {
    final wymiary = context.wymiary;
    final tekst = Theme.of(context).textTheme;
    final kolory = koloryStatusu(context, projekt.status);
    final liczba = NumberFormat.decimalPattern(context.jezykFormatow);
    return SizedBox(
      width: 160,
      child: Card(
        child: Padding(
          padding: EdgeInsets.all(wymiary.odstepDuzy),
          child: Column(
            spacing: wymiary.odstepSredni,
            children: [
              SizedBox.square(
                dimension: 64,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: projekt.ukonczone / projekt.wszystkie,
                        color: kolory.kolor,
                        backgroundColor: kolory.kontener,
                      ),
                    ),
                    // Liczba w kole o stałej średnicy rośnie najwyżej o 30%.
                    // Tę samą informację niesie pełny tekst pod kołem,
                    // więc czytnik ekranu liczbę pomija.
                    ExcludeSemantics(
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.3,
                        child: Text(
                          liczba.format(projekt.ukonczone),
                          style: tekst.titleMedium,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                projekt.nazwa,
                style: tekst.titleSmall,
                textAlign: TextAlign.center,
              ),
              Text(
                context.l10n.arbUkonczono(projekt.ukonczone, projekt.wszystkie),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
