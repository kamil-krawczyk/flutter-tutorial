import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_4/jezyk.dart';
import '../m1_4/preferencje.dart';
import '../m2_2/statusy.dart';
import '../m2_3/tryb_motywu.dart';
import '../m2_4/wybrany_akcent.dart';
import '../m2_5/wybrana_skorka.dart';
import '../m2_6/aplikacja_dostepnosci.dart';
import '../m2_6/ustawienia_dostepnosci.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';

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
      child: const AplikacjaDostepnosci(ekran: EkranPrzegladu()),
    ),
  );
}

/// Mały ekran z tym, co zmienia motyw: pasek, przyciski, pole,
/// karty projektów i zdanie z liczbą. Testy golden robią mu zdjęcia.
class EkranPrzegladu extends StatelessWidget {
  const EkranPrzegladu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.goldenTytul),
        actions: [
          IconButton(
            onPressed: () {},
            tooltip: l10n.dostepnoscTytul,
            icon: const Icon(Icons.contrast),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.all(wymiary.odstepDuzy),
        children: [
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
          SizedBox(height: wymiary.odstepDuzy),
          TextField(
            decoration: InputDecoration(
              labelText: l10n.skorkiSzukaj,
              prefixIcon: const Icon(Icons.search),
            ),
          ),
          SizedBox(height: wymiary.odstepSredni),
          Text(l10n.arbDodalZadania('Ala', 'zenski', 3)),
          for (final projekt in projektyPrzykladowe.take(2))
            KartaProjektu(projekt),
        ],
      ),
    );
  }
}
