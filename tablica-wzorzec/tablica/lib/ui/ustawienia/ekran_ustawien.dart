import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../wspolne/rama.dart';
import 'ustawienia.dart';

/// Język i motyw: zmiana działa od razu i zostaje zapamiętana.
class EkranUstawien extends ConsumerWidget {
  const EkranUstawien({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final naglowek = Theme.of(context).textTheme.titleMedium;
    // main() wczytał oba przed pierwszą klatką, więc wartości już są.
    final jezyk = ref.watch(jezykAplikacjiProvider).value;
    final tryb =
        ref.watch(trybMotywuProvider).value ?? trybMotywuUruchomienia();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.ustawieniaTytul)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(l10n.ustawieniaJezyk, style: naglowek),
              const SizedBox(height: 8),
              SegmentedButton<Locale?>(
                expandedInsets: EdgeInsets.zero,
                segments: [
                  ButtonSegment(
                    value: null,
                    label: Text(l10n.ustawieniaJakWSystemie),
                  ),
                  // Każdy język podpisany w nim samym: „Polski”, „English”.
                  for (final dostepny in AppLocalizations.supportedLocales)
                    ButtonSegment(
                      value: dostepny,
                      label: Text(
                        lookupAppLocalizations(dostepny).ustawieniaNazwaJezyka,
                      ),
                    ),
                ],
                selected: {jezyk},
                onSelectionChanged: (wybor) => ref
                    .read(jezykAplikacjiProvider.notifier)
                    .ustaw(wybor.single),
              ),
              const SizedBox(height: 24),
              Text(l10n.ustawieniaMotyw, style: naglowek),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                expandedInsets: EdgeInsets.zero,
                segments: [
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: const Icon(Icons.brightness_auto),
                    label: Text(l10n.ustawieniaJakWSystemie),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: const Icon(Icons.light_mode),
                    label: Text(l10n.ustawieniaMotywJasny),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: const Icon(Icons.dark_mode),
                    label: Text(l10n.ustawieniaMotywCiemny),
                  ),
                ],
                selected: {tryb},
                onSelectionChanged: (wybor) =>
                    ref.read(trybMotywuProvider.notifier).ustaw(wybor.single),
              ),
              const SizedBox(height: 24),
              Text(l10n.ustawieniaFormaty, style: naglowek),
              const PodgladFormatow(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Przykładowa data i liczba w zapisie bieżącego języka aplikacji.
class PodgladFormatow extends StatelessWidget {
  const PodgladFormatow({super.key});

  /// Ta sama chwila i liczba w każdym języku: zmienia się tylko zapis.
  static final przykladowaChwila = DateTime(2026, 12, 31, 14, 30);
  static const przykladowaLiczba = 1234567.89;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Język, który MaterialApp naprawdę wybrał: także przy „jak w systemie”.
    final jezyk = l10n.localeName;
    final wiersze = [
      (
        l10n.ustawieniaData,
        DateFormat.yMMMMEEEEd(jezyk).format(przykladowaChwila),
      ),
      (l10n.ustawieniaGodzina, DateFormat.jm(jezyk).format(przykladowaChwila)),
      (
        l10n.ustawieniaLiczba,
        NumberFormat.decimalPattern(jezyk).format(przykladowaLiczba),
      ),
    ];
    return Column(
      children: [
        for (final (etykieta, wartosc) in wiersze)
          ListTile(title: Text(wartosc), subtitle: Text(etykieta)),
      ],
    );
  }
}
