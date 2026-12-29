import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/zadanie.dart';
import '../wspolne/aplikacja.dart';
import 'podglad.dart';
import 'repozytorium.dart';
import 'zadania_serwera.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranZadanSerwera())),
  );
}

/// Wykonuje akcję na serwerze; gdy się nie uda, pokazuje SnackBar.
Future<void> zapisz(BuildContext context, Future<void> Function() akcja) async {
  try {
    await akcja();
  } on BladSerwera {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.l10n.asyncBladZapisu)));
  }
}

class EkranZadanSerwera extends ConsumerWidget {
  const EkranZadanSerwera({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Odświeżenie nie powiodło się, ale stare dane zostały: powiedz o tym.
    ref.listen(zadaniaSerweraProvider, (poprzedni, nowy) {
      if (nowy case AsyncError(isLoading: false, hasValue: true)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.asyncBladOdswiezania)),
        );
      }
    });

    final stan = ref.watch(zadaniaSerweraProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.asyncTytul),
        actions: [
          IconButton(
            tooltip: context.l10n.asyncOdswiez,
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(zadaniaSerweraProvider),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: PoleZadaniaSerwera(),
              ),
              if (stan.isLoading && stan.hasValue)
                const LinearProgressIndicator(),
              Expanded(
                child: switch (stan) {
                  // Są dane, także stare: podczas odświeżania i ponawiania.
                  AsyncValue(:final value?) => ListView(
                    children: [
                      for (final z in value)
                        WierszZadaniaSerwera(key: ValueKey(z.id), zadanie: z),
                    ],
                  ),
                  // Błąd bez danych i bez trwającej próby.
                  AsyncError(isLoading: false) => WidokBledu(
                    onPonow: () => ref.invalidate(zadaniaSerweraProvider),
                  ),
                  // Pierwsze ładowanie albo ponowna próba bez danych.
                  _ => const Center(child: CircularProgressIndicator()),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pole nowego zadania. Na czas zapisu przycisk jest wyłączony.
class PoleZadaniaSerwera extends ConsumerStatefulWidget {
  const PoleZadaniaSerwera({super.key});

  @override
  ConsumerState<PoleZadaniaSerwera> createState() => _PoleZadaniaSerweraState();
}

class _PoleZadaniaSerweraState extends ConsumerState<PoleZadaniaSerwera> {
  final _kontroler = TextEditingController();
  var _zapisuje = false;

  @override
  void dispose() {
    _kontroler.dispose();
    super.dispose();
  }

  Future<void> _dodaj() async {
    final tytul = _kontroler.text.trim();
    if (tytul.isEmpty || _zapisuje) return;
    setState(() => _zapisuje = true);
    await zapisz(context, () async {
      await ref.read(zadaniaSerweraProvider.notifier).dodaj(tytul);
      if (mounted) _kontroler.clear();
    });
    if (mounted) setState(() => _zapisuje = false);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _kontroler,
            decoration: InputDecoration(
              labelText: context.l10n.notifierNoweZadanie,
            ),
            onSubmitted: (_) => _dodaj(),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
          onPressed: _zapisuje ? null : _dodaj,
          icon: const Icon(Icons.add),
          label: Text(context.l10n.notifierDodaj),
        ),
      ],
    );
  }
}

class WierszZadaniaSerwera extends ConsumerWidget {
  const WierszZadaniaSerwera({super.key, required this.zadanie});

  final Zadanie zadanie;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CheckboxListTile(
      controlAffinity: ListTileControlAffinity.leading,
      value: zadanie.zrobione,
      onChanged: (_) => zapisz(
        context,
        () => ref.read(zadaniaSerweraProvider.notifier).przelacz(zadanie.id),
      ),
      title: Text(zadanie.tytul),
      secondary: IconButton(
        tooltip: context.l10n.notifierUsun,
        icon: const Icon(Icons.delete_outline),
        onPressed: () => zapisz(
          context,
          () => ref.read(zadaniaSerweraProvider.notifier).usun(zadanie.id),
        ),
      ),
    );
  }
}
