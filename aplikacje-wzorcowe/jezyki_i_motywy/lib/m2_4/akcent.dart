import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_4/jezyk.dart';
import '../m1_4/preferencje.dart';
import '../m2_1/anatomia.dart' show szesnastkowo;
import '../m2_2/statusy.dart';
import '../m2_3/tryb_motywu.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';
import 'aplikacja_akcentu.dart';
import 'kontrast.dart';
import 'paleta.dart';
import 'wlasny_kolor.dart';
import 'wybrany_akcent.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {
        WybranyJezyk.klucz,
        WybranyMotyw.klucz,
        ...WybranyAkcent.klucze,
      },
    ),
  );
  runApp(
    ProviderScope(
      overrides: [preferencjeProvider.overrideWithValue(preferencje)],
      child: const AplikacjaAkcentu(ekran: EkranAkcentu()),
    ),
  );
}

/// Nazwa poziomu kontrastu: wartość `select` w komunikacie ARB.
String nazwaKontrastu(double poziom) => switch (poziom) {
  0.5 => 'sredni',
  1.0 => 'wysoki',
  _ => 'standardowy',
};

/// Wybór koloru akcentu, wariantu i kontrastu z podglądem.
class EkranAkcentu extends ConsumerWidget {
  const EkranAkcentu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    final tekst = Theme.of(context).textTheme;
    final akcent = ref.watch(wybranyAkcentProvider);
    final systemowy = ref.watch(kolorSystemuProvider);
    WybranyAkcent ustawienia() => ref.read(wybranyAkcentProvider.notifier);
    // Kolor spoza palety dostaje własną próbkę.
    final wlasny = paletaAkcentow.containsValue(akcent.kolor)
        ? null
        : akcent.kolor;
    final odstep = SizedBox(height: wymiary.odstepDuzy);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.akcentTytul)),
      body: ListView(
        padding: EdgeInsets.all(wymiary.odstepDuzy),
        children: [
          Text(l10n.akcentKolory, style: tekst.titleMedium),
          SizedBox(height: wymiary.odstepSredni),
          Wrap(
            spacing: wymiary.odstepSredni,
            runSpacing: wymiary.odstepSredni,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final MapEntry(key: nazwa, value: kolor)
                  in paletaAkcentow.entries)
                Probka(
                  kolor: kolor,
                  opis: l10n.akcentKolor(nazwa),
                  wybrana: akcent.kolor == kolor,
                  onTap: () => ustawienia().ustawKolor(kolor),
                ),
              if (wlasny != null)
                Probka(
                  kolor: wlasny,
                  opis: l10n.akcentWlasnyKolor(szesnastkowo(wlasny)),
                  wybrana: true,
                ),
              OutlinedButton.icon(
                onPressed: () async {
                  final zrodlo = ref.read(zrodloAkcentuProvider);
                  final kolor = await wybierzWlasnyKolor(context, zrodlo);
                  if (kolor != null) await ustawienia().ustawKolor(kolor);
                },
                icon: const Icon(Icons.colorize),
                label: Text(l10n.akcentWlasny),
              ),
            ],
          ),
          if (systemowy != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.akcentSystem),
              subtitle: Text(szesnastkowo(systemowy)),
              value: akcent.kolor == null,
              // Wyłączenie zostawia ten sam kolor, już jako wybrany.
              onChanged: (z) => ustawienia().ustawKolor(z ? null : systemowy),
            )
          else ...[
            SizedBox(height: wymiary.odstepSredni),
            Text(l10n.akcentSystemBrak, style: tekst.bodySmall),
          ],
          odstep,
          Text(l10n.akcentWariant, style: tekst.titleMedium),
          SizedBox(height: wymiary.odstepSredni),
          SegmentedButton<DynamicSchemeVariant>(
            segments: [
              for (final wariant in wariantyAkcentu)
                ButtonSegment(
                  value: wariant,
                  label: Text(l10n.akcentNazwaWariantu(wariant.name)),
                ),
            ],
            selected: {akcent.wariant},
            onSelectionChanged: (w) => ustawienia().ustawWariant(w.single),
          ),
          odstep,
          Text(l10n.akcentKontrast, style: tekst.titleMedium),
          SizedBox(height: wymiary.odstepSredni),
          SegmentedButton<double>(
            segments: [
              for (final poziom in poziomyKontrastu)
                ButtonSegment(
                  value: poziom,
                  label: Text(l10n.akcentPoziom(nazwaKontrastu(poziom))),
                ),
            ],
            selected: {akcent.kontrast},
            onSelectionChanged: (k) => ustawienia().ustawKontrast(k.single),
          ),
          odstep,
          const Ostrzezenia(),
          Text(l10n.akcentPodglad, style: tekst.titleMedium),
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
          for (final projekt in projektyPrzykladowe) KartaProjektu(projekt),
        ],
      ),
    );
  }
}

/// Okrągła próbka koloru; wybrana ma grubszą obwódkę.
class Probka extends StatelessWidget {
  const Probka({
    super.key,
    required this.kolor,
    required this.opis,
    required this.wybrana,
    this.onTap,
  });

  final Color kolor;
  final String opis;
  final bool wybrana;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final schemat = Theme.of(context).colorScheme;
    return Tooltip(
      message: opis,
      child: Semantics(
        button: true,
        selected: wybrana,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: kolor,
              shape: BoxShape.circle,
              border: Border.all(
                color: wybrana ? schemat.onSurface : schemat.outlineVariant,
                width: wybrana ? 3 : 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ostrzeżenia o kolorze bez barwy i o słabym kontraście palety.
class Ostrzezenia extends ConsumerWidget {
  const Ostrzezenia({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    final kolory = context.statusy.ostrzezenie;
    final akcent = ref.watch(wybranyAkcentProvider);
    final motywy = ref.watch(motywyAkcentuProvider);
    final komunikaty = [
      if (akcent.wariant != DynamicSchemeVariant.fidelity &&
          bezBarwy(ref.watch(zrodloAkcentuProvider)))
        l10n.akcentBezBarwy,
      for (final (nazwa, motyw) in [
        ('jasny', motywy.jasny),
        ('ciemny', motywy.ciemny),
      ])
        for (final (para, wartosc) in slabeKontrasty(motyw.colorScheme))
          l10n.akcentSlabyKontrast(nazwa, para.nazwa, wartosc, progKontrastu),
    ];
    if (komunikaty.isEmpty) return const SizedBox.shrink();
    final styl = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: kolory.naKontenerze);
    return Container(
      margin: EdgeInsets.only(bottom: wymiary.odstepDuzy),
      padding: EdgeInsets.all(wymiary.odstepSredni),
      decoration: BoxDecoration(
        color: kolory.kontener,
        borderRadius: BorderRadius.circular(wymiary.promienMaly),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: wymiary.odstepSredni,
        children: [
          Icon(Icons.warning_amber, color: kolory.naKontenerze),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: wymiary.odstepMaly,
              children: [for (final k in komunikaty) Text(k, style: styl)],
            ),
          ),
        ],
      ),
    );
  }
}
