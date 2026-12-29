import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/zadanie.dart';
import '../wspolne/aplikacja.dart';
import 'repozytorium.dart';

/// Lista zadań pobrana z serwera. Tylko do odczytu.
final zadaniaZSerweraProvider = FutureProvider<List<Zadanie>>((ref) {
  return ref.watch(repozytoriumProvider).pobierz();
});

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranPodgladu())),
  );
}

class EkranPodgladu extends ConsumerWidget {
  const EkranPodgladu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stan = ref.watch(zadaniaZSerweraProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.asyncTytul),
        actions: [
          IconButton(
            tooltip: context.l10n.asyncOdswiez,
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(zadaniaZSerweraProvider),
          ),
        ],
      ),
      body: Column(
        children: [
          // Odświeżanie: stare dane zostają, a nad nimi pasek postępu.
          if (stan.isLoading && stan.hasValue) const LinearProgressIndicator(),
          Expanded(
            child: switch (stan) {
              AsyncData(:final value) => ListaPodgladu(zadania: value),
              AsyncError() => WidokBledu(
                onPonow: () => ref.invalidate(zadaniaZSerweraProvider),
              ),
              AsyncLoading() => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    if (stan.retrying) ...[
                      const SizedBox(height: 16),
                      Text(context.l10n.asyncPonawiam),
                    ],
                  ],
                ),
              ),
            },
          ),
        ],
      ),
    );
  }
}

class ListaPodgladu extends StatelessWidget {
  const ListaPodgladu({super.key, required this.zadania});

  final List<Zadanie> zadania;

  @override
  Widget build(BuildContext context) {
    if (zadania.isEmpty) return Center(child: Text(context.l10n.asyncPusto));
    return ListView(
      children: [
        for (final z in zadania)
          ListTile(
            key: ValueKey(z.id),
            leading: Icon(
              z.zrobione ? Icons.check_circle : Icons.radio_button_unchecked,
            ),
            title: Text(z.tytul),
          ),
      ],
    );
  }
}

/// Komunikat błędu z przyciskiem ponowienia. Używa go też ekran_zadan.dart.
class WidokBledu extends StatelessWidget {
  const WidokBledu({super.key, required this.onPonow});

  final VoidCallback onPonow;

  @override
  Widget build(BuildContext context) {
    final motyw = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off, size: 48, color: motyw.colorScheme.error),
          const SizedBox(height: 16),
          Text(
            context.l10n.asyncBladLadowania,
            style: motyw.textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: onPonow,
            child: Text(context.l10n.asyncSprobujPonownie),
          ),
        ],
      ),
    );
  }
}
