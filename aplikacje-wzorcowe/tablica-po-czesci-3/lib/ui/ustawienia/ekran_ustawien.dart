import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../wspolne/rama.dart';
import '../../wspolne/skorki.dart';
import 'ustawienia.dart';
import 'wyglad.dart';

/// Język, motyw i wygląd: zmiana działa od razu i zostaje zapamiętana.
class EkranUstawien extends ConsumerWidget {
  const EkranUstawien({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final naglowek = Theme.of(context).textTheme.titleMedium;
    // main() wczytał wszystkie przed pierwszą klatką, więc wartości już są.
    final jezyk = ref.watch(jezykAplikacjiProvider).value;
    final tryb =
        ref.watch(trybMotywuProvider).value ?? trybMotywuUruchomienia();
    final wyglad = ref.watch(ustawieniaWygladuProvider).value ?? const Wyglad();
    void zmien(Wyglad Function(Wyglad) zmiana) =>
        ref.read(ustawieniaWygladuProvider.notifier).zmien(zmiana);
    final procent = NumberFormat.percentPattern(l10n.localeName);
    const odstep = SizedBox(height: 24);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.ustawieniaTytul)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(l10n.ustawieniaJezyk, style: naglowek),
              RadioGroup<Locale?>(
                groupValue: jezyk,
                onChanged: (wybor) =>
                    ref.read(jezykAplikacjiProvider.notifier).ustaw(wybor),
                child: Column(
                  children: [
                    RadioListTile<Locale?>(
                      value: null,
                      title: Text(l10n.ustawieniaJakWSystemie),
                    ),
                    // Każdy język podpisany w nim samym: „Polski”, „English”.
                    for (final dostepny in AppLocalizations.supportedLocales)
                      RadioListTile<Locale?>(
                        value: dostepny,
                        title: Text(
                          lookupAppLocalizations(dostepny)
                              .ustawieniaNazwaJezyka,
                        ),
                      ),
                  ],
                ),
              ),
              odstep,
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
              odstep,
              Text(l10n.ustawieniaAkcent, style: naglowek),
              const SizedBox(height: 8),
              WyborAkcentu(
                wyglad: wyglad,
                onWybor: (akcent) => zmien((w) => w.copyWith(akcent: akcent)),
              ),
              odstep,
              Text(l10n.ustawieniaSkorka, style: naglowek),
              RadioGroup<String>(
                groupValue: wyglad.skorka,
                onChanged: (id) => zmien((w) => w.copyWith(skorka: id)),
                child: Column(
                  children: [
                    for (final s in skorki)
                      RadioListTile<String>(
                        value: s.id,
                        title: Text(l10n.ustawieniaNazwaSkorki(s.id)),
                      ),
                  ],
                ),
              ),
              odstep,
              Text(l10n.ustawieniaRozmiarTekstu, style: naglowek),
              RadioGroup<double?>(
                groupValue: wyglad.skalaTekstu,
                onChanged: (skala) =>
                    zmien((w) => w.copyWith(skalaTekstu: skala)),
                child: Column(
                  children: [
                    for (final skala in skaleTekstu)
                      RadioListTile<double?>(
                        value: skala,
                        title: Text(switch (skala) {
                          null => l10n.ustawieniaJakWSystemie,
                          final s => procent.format(s),
                        }),
                      ),
                  ],
                ),
              ),
              SwitchListTile(
                title: Text(l10n.ustawieniaWysokiKontrast),
                subtitle: Text(l10n.ustawieniaWysokiKontrastOpis),
                value: wyglad.wysokiKontrast,
                onChanged: (wlaczony) =>
                    zmien((w) => w.copyWith(wysokiKontrast: wlaczony)),
              ),
              SwitchListTile(
                title: Text(l10n.ustawieniaWiekszeKontrolki),
                subtitle: Text(l10n.ustawieniaWiekszeKontrolkiOpis),
                value: wyglad.wiekszeKontrolki,
                onChanged: (wlaczone) =>
                    zmien((w) => w.copyWith(wiekszeKontrolki: wlaczone)),
              ),
              odstep,
              Text(l10n.ustawieniaFormaty, style: naglowek),
              const PodgladFormatow(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kolory akcentu jako okrągłe próbki. Skórka marki ma własny kolor,
/// więc przy niej wybór jest wyłączony.
class WyborAkcentu extends StatelessWidget {
  const WyborAkcentu({super.key, required this.wyglad, required this.onWybor});

  final Wyglad wyglad;
  final ValueChanged<String> onWybor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final marka = skorka(wyglad.skorka).marka != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: nazwa, value: kolor) in akcenty.entries)
              _probka(context, nazwa, kolor, wylaczony: marka),
          ],
        ),
        if (marka) ...[
          const SizedBox(height: 8),
          Text(l10n.ustawieniaAkcentSkorki),
        ],
      ],
    );
  }

  /// Próbka w kolorach, które z tego akcentu zrobi fromSeed: tło
  /// primary, znaczek wyboru onPrimary, więc znaczek ma zawsze kontrast.
  Widget _probka(
    BuildContext context,
    String nazwa,
    Color kolor, {
    required bool wylaczony,
  }) {
    final schemat = ColorScheme.fromSeed(
      seedColor: kolor,
      brightness: Theme.of(context).brightness,
    );
    return IconButton.filled(
      tooltip: context.l10n.ustawieniaKolor(nazwa),
      isSelected: !wylaczony && wyglad.akcent == nazwa,
      onPressed: wylaczony ? null : () => onWybor(nazwa),
      style: IconButton.styleFrom(
        backgroundColor: schemat.primary,
        foregroundColor: schemat.onPrimary,
      ),
      icon: const SizedBox.square(dimension: 24),
      selectedIcon: const Icon(Icons.check),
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
