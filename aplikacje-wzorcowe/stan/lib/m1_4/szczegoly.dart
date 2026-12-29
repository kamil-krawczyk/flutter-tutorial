import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/zadanie.dart';
import '../m1_3/ekran_zadan.dart' show zapisz;
import '../m1_3/podglad.dart';
import '../m1_3/repozytorium.dart';
import '../m1_3/zadania_serwera.dart' show ponawiajBledySerwera;
import '../wspolne/aplikacja.dart';
import 'pamiec_podreczna.dart';
import 'repozytorium_szczegolow.dart';

/// Szczegóły jednego zadania. Argument rodziny trafia do konstruktora.
class SzczegolyZadania extends AsyncNotifier<Zadanie> {
  SzczegolyZadania(this._id);

  final int _id;

  @override
  Future<Zadanie> build() {
    debugPrint('szczegóły $_id: pobieram');
    ref.onDispose(() => debugPrint('szczegóły $_id: onDispose'));
    ref.zachowajPrzez(const Duration(seconds: 30));
    return ref.watch(repozytoriumProvider).pobierzZadanie(_id);
  }

  Future<void> przelacz() async {
    final zmienione = await ref.read(repozytoriumProvider).przelacz(_id);
    if (!ref.mounted) return;
    state = AsyncData(zmienione);
    // Lista na poprzednim ekranie ma już nieaktualny stan tego zadania.
    ref.invalidate(zadaniaZSerweraProvider);
  }
}

final szczegolyZadaniaProvider = AsyncNotifierProvider.autoDispose
    .family<SzczegolyZadania, Zadanie, int>(
      SzczegolyZadania.new,
      retry: ponawiajBledySerwera,
    );

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranListy())));
}

class EkranListy extends ConsumerWidget {
  const EkranListy({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stan = ref.watch(zadaniaZSerweraProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.asyncTytul)),
      body: switch (stan) {
        AsyncValue(:final value?) => ListView(
          children: [
            for (final z in value)
              ListTile(
                key: ValueKey(z.id),
                leading: Icon(
                  z.zrobione
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                ),
                title: Text(z.tytul),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => EkranSzczegolow(id: z.id),
                  ),
                ),
              ),
          ],
        ),
        AsyncError(isLoading: false) => WidokBledu(
          onPonow: () => ref.invalidate(zadaniaZSerweraProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class EkranSzczegolow extends ConsumerWidget {
  const EkranSzczegolow({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stan = ref.watch(szczegolyZadaniaProvider(id));
    final tekst = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.rodzinyTytul(id))),
      body: Center(
        child: switch (stan) {
          AsyncValue(:final value?) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(value.tytul, style: tekst.headlineMedium),
              const SizedBox(height: 16),
              Chip(
                avatar: Icon(
                  value.zrobione
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                ),
                label: Text(
                  value.zrobione
                      ? context.l10n.rodzinyZrobione
                      : context.l10n.rodzinyDoZrobienia,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.tonal(
                onPressed: () => zapisz(
                  context,
                  () => ref
                      .read(szczegolyZadaniaProvider(id).notifier)
                      .przelacz(),
                ),
                child: Text(
                  value.zrobione
                      ? context.l10n.rodzinyOznaczNiezrobione
                      : context.l10n.rodzinyOznaczZrobione,
                ),
              ),
            ],
          ),
          AsyncError(error: BrakZadania()) => Text(
            context.l10n.rodzinyBrak,
            style: tekst.titleMedium,
          ),
          AsyncError(isLoading: false) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(context.l10n.rodzinyBlad, style: tekst.titleMedium),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: () => ref.invalidate(
                  szczegolyZadaniaProvider(id),
                  asReload: true,
                ),
                child: Text(context.l10n.asyncSprobujPonownie),
              ),
            ],
          ),
          _ => const CircularProgressIndicator(),
        },
      ),
    );
  }
}
