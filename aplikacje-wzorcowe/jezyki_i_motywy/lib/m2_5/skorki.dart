import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_4/jezyk.dart';
import '../m1_4/preferencje.dart';
import '../m2_1/anatomia.dart' show szesnastkowo;
import '../m2_2/statusy.dart';
import '../m2_3/tryb_motywu.dart';
import '../m2_4/aplikacja_akcentu.dart';
import '../m2_4/wybrany_akcent.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';
import 'skorka.dart';
import 'wybrana_skorka.dart';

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
      child: AplikacjaAkcentu(
        motywy: motywySkorkiProvider,
        ekran: const EkranSkorek(),
      ),
    ),
  );
}

/// Wybór skórki, wczytanie skórki z adresu i podgląd.
class EkranSkorek extends ConsumerStatefulWidget {
  const EkranSkorek({super.key});

  @override
  ConsumerState<EkranSkorek> createState() => _EkranSkorekState();
}

class _EkranSkorekState extends ConsumerState<EkranSkorek> {
  final _adres = TextEditingController();
  var _bledy = <BladSkorki>[];
  var _wczytywanie = false;

  @override
  void dispose() {
    _adres.dispose();
    super.dispose();
  }

  Future<void> _wczytaj() async {
    final adres = Uri.tryParse(_adres.text.trim());
    setState(() => _wczytywanie = true);
    final bledy = adres == null
        ? [(kod: 'zlyAdres', pole: _adres.text)]
        : await ref.read(skorkaZAdresuProvider.notifier).wczytaj(adres);
    if (!mounted) return;
    setState(() {
      _bledy = bledy;
      _wczytywanie = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    final tekst = Theme.of(context).textTheme;
    final jezyk = Localizations.localeOf(context).languageCode;
    final odstep = SizedBox(height: wymiary.odstepDuzy);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.skorkiTytul)),
      body: ListView(
        padding: EdgeInsets.all(wymiary.odstepDuzy),
        children: [
          Text(l10n.skorkiWybor, style: tekst.titleMedium),
          RadioGroup<String>(
            groupValue: ref.watch(aktywnaSkorkaProvider).id,
            onChanged: (id) =>
                ref.read(wybranaSkorkaProvider.notifier).ustaw(id!),
            child: Column(
              children: [
                for (final skorka in ref.watch(dostepneSkorkiProvider))
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    value: skorka.id,
                    // Nazwa to dane skórki: w jej pliku, w kilku językach.
                    title: Text(skorka.nazwa(jezyk)),
                    subtitle: Text(switch (skorka.paleta) {
                      null => l10n.skorkiPaletaUzytkownika,
                      final paleta => l10n.skorkiStalaPaleta(
                        szesnastkowo(paleta.kolor),
                      ),
                    }),
                  ),
              ],
            ),
          ),
          odstep,
          Text(l10n.skorkiZAdresu, style: tekst.titleMedium),
          SizedBox(height: wymiary.odstepSredni),
          Row(
            spacing: wymiary.odstepSredni,
            children: [
              Expanded(
                child: TextField(
                  controller: _adres,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(labelText: l10n.skorkiAdres),
                  onSubmitted: (_) => _wczytaj(),
                ),
              ),
              FilledButton(
                onPressed: _wczytywanie ? null : _wczytaj,
                child: Text(l10n.skorkiWczytaj),
              ),
            ],
          ),
          for (final blad in _bledy)
            Padding(
              padding: EdgeInsets.only(top: wymiary.odstepMaly),
              child: Text(
                l10n.skorkiBlad(blad.kod, blad.pole),
                style: tekst.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          odstep,
          Text(l10n.skorkiPodglad, style: tekst.titleMedium),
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
          TextField(
            decoration: InputDecoration(
              labelText: l10n.skorkiSzukaj,
              prefixIcon: const Icon(Icons.search),
            ),
          ),
          SizedBox(height: wymiary.odstepSredni),
          for (final projekt in projektyPrzykladowe) KartaProjektu(projekt),
        ],
      ),
    );
  }
}
