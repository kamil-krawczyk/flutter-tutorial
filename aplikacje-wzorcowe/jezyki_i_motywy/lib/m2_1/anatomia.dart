import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/dziennik.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import 'motyw_ze_schematu.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranAnatomii())),
  );
}

/// Kolor jako #RRGGBB (bez krycia).
String szesnastkowo(Color kolor) =>
    '#${(kolor.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}'
        .toUpperCase();

/// Paleta z koloru źródłowego w wybranym wariancie i poziomie kontrastu
/// oraz podgląd komponentów z lokalnym motywem.
class EkranAnatomii extends StatefulWidget {
  const EkranAnatomii({super.key});

  @override
  State<EkranAnatomii> createState() => _EkranAnatomiiState();
}

class _EkranAnatomiiState extends State<EkranAnatomii> {
  var _wariant = DynamicSchemeVariant.tonalSpot;
  var _kontrast = 0.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final motyw = Theme.of(context);
    final schemat = ColorScheme.fromSeed(
      seedColor: kolorZrodlowy,
      brightness: motyw.brightness,
      dynamicSchemeVariant: _wariant,
      contrastLevel: _kontrast,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.anatomiaTytul)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownMenu<DynamicSchemeVariant>(
            label: Text(l10n.anatomiaWariant),
            initialSelection: _wariant,
            onSelected: (wariant) =>
                setState(() => _wariant = wariant ?? _wariant),
            dropdownMenuEntries: [
              // Nazwy wariantów to nazwy z API: zostają bez tłumaczenia.
              for (final wariant in DynamicSchemeVariant.values)
                DropdownMenuEntry(value: wariant, label: wariant.name),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            l10n.anatomiaKontrast(_kontrast),
            style: motyw.textTheme.titleSmall,
          ),
          Slider(
            value: _kontrast,
            min: -1,
            max: 1,
            divisions: 4,
            onChanged: (kontrast) => setState(() => _kontrast = kontrast),
          ),
          // Poniżej obowiązuje motyw zbudowany z wybranej palety.
          Theme(data: motywZeSchematu(schemat), child: const PodgladMotywu()),
        ],
      ),
    );
  }
}

/// Role palety i komponenty w motywie z najbliższego Theme.
class PodgladMotywu extends StatelessWidget {
  const PodgladMotywu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final motyw = Theme.of(context);
    final schemat = motyw.colorScheme;
    // Pary „tło + treść na nim”. Nazwy ról to nazwy z API.
    final role = [
      ('primary', schemat.primary, schemat.onPrimary),
      (
        'primaryContainer',
        schemat.primaryContainer,
        schemat.onPrimaryContainer,
      ),
      (
        'secondaryContainer',
        schemat.secondaryContainer,
        schemat.onSecondaryContainer,
      ),
      (
        'tertiaryContainer',
        schemat.tertiaryContainer,
        schemat.onTertiaryContainer,
      ),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(l10n.anatomiaPodglad, style: motyw.textTheme.titleMedium),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (nazwa, tlo, tresc) in role)
                  Container(
                    width: 160,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: tlo,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$nazwa\n${szesnastkowo(tlo)}',
                      style: motyw.textTheme.labelMedium?.copyWith(
                        color: tresc,
                      ),
                    ),
                  ),
              ],
            ),
            Text(
              l10n.arbDodalZadania(ala.imie, ala.rodzaj.name, 3),
              style: motyw.textTheme.bodyLarge,
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: () {},
                  child: Text(l10n.anatomiaZapisz),
                ),
                FilledButton.tonal(
                  onPressed: () {},
                  child: Text(l10n.anatomiaSzkic),
                ),
                OutlinedButton(
                  onPressed: () {},
                  child: Text(l10n.anatomiaAnuluj),
                ),
                FilledButton(
                  onPressed: null,
                  child: Text(l10n.anatomiaNiedostepny),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
