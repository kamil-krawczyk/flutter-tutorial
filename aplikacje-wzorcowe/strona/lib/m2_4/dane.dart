import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/dane.dart';
import '../wspolne/aplikacja.dart';
import 'magazyn.dart';
import 'notatki.dart';
import 'ulubione.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranDanych())));
}

/// Ulubione w shared_preferences, stan magazynu i notatki w drift.
class EkranDanych extends StatelessWidget {
  const EkranDanych({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final naglowek = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.daneTytul)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.daneUlubione, style: naglowek),
          const ListaUlubionych(),
          const Divider(height: 32),
          Text(l10n.daneMagazyn, style: naglowek),
          const SizedBox(height: 8),
          const StanMagazynuWidok(),
          const Divider(height: 32),
          Text(l10n.daneNotatki, style: naglowek),
          const Notatnik(),
        ],
      ),
    );
  }
}

class ListaUlubionych extends ConsumerWidget {
  const ListaUlubionych({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final ulubione = ref.watch(ulubioneProvider).value ?? const {};
    return Column(
      children: [
        for (final przepis in przepisy)
          ListTile(
            title: Text(przepis.nazwa),
            trailing: IconButton(
              tooltip: ulubione.contains(przepis.id)
                  ? l10n.daneUsunUlubiony
                  : l10n.daneDodajUlubiony,
              isSelected: ulubione.contains(przepis.id),
              icon: const Icon(Icons.star_border),
              selectedIcon: const Icon(Icons.star),
              onPressed: () =>
                  ref.read(ulubioneProvider.notifier).przelacz(przepis.id),
            ),
          ),
      ],
    );
  }
}

class Notatnik extends ConsumerStatefulWidget {
  const Notatnik({super.key});

  @override
  ConsumerState<Notatnik> createState() => _NotatnikState();
}

class _NotatnikState extends ConsumerState<Notatnik> {
  final _tresc = TextEditingController();

  @override
  void dispose() {
    _tresc.dispose();
    super.dispose();
  }

  Future<void> _dodaj() async {
    final tresc = _tresc.text.trim();
    if (tresc.isEmpty) return;
    await ref.read(bazaProvider).dodaj(tresc);
    _tresc.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final notatki = ref.watch(tresciNotatekProvider).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _tresc,
                decoration: InputDecoration(labelText: l10n.daneNowaNotatka),
                onSubmitted: (_) => _dodaj(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(onPressed: _dodaj, child: Text(l10n.daneDodaj)),
          ],
        ),
        for (final notatka in notatki)
          ListTile(leading: const Icon(Icons.notes), title: Text(notatka)),
      ],
    );
  }
}

class StanMagazynuWidok extends ConsumerWidget {
  const StanMagazynuWidok({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final baza = ref.watch(magazynBazyProvider);
    final stan = ref.watch(stanMagazynuProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        if (stan != null) ...[
          Text(l10n.daneZajete(stan.zajete / 1e3, stan.limit / 1e6)),
          Text(stan.trwaly ? l10n.daneTrwalyTak : l10n.daneTrwalyNie),
          Text(l10n.daneKlucze(stan.klucze.join(', '))),
        ],
        Text(
          baza == null
              ? l10n.daneBazaZamknieta
              : l10n.daneBaza(baza.magazyn, baza.brakuje),
        ),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.tonal(
              onPressed: () async {
                await ref.read(magazynProvider).poprosOTrwalosc();
                ref.invalidate(stanMagazynuProvider);
              },
              child: Text(l10n.daneProsba),
            ),
            OutlinedButton(
              onPressed: () => ref.invalidate(stanMagazynuProvider),
              child: Text(l10n.daneOdswiez),
            ),
          ],
        ),
      ],
    );
  }
}
