import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../dane/repozytorium_zadan.dart';
import '../../sesja/sesja.dart';
import '../../wspolne/rama.dart';
import '../komunikaty.dart';
import 'projekty.dart';

class EkranProjektow extends ConsumerWidget {
  const EkranProjektow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projekty = ref.watch(projektyProvider);
    final email = switch (ref.watch(sesjaProvider).value) {
      Zalogowany(:final email) => email,
      _ => '',
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.projektyTytul),
        actions: [
          IconButton(
            tooltip: context.l10n.odswiez,
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(projektyProvider),
          ),
          IconButton(
            tooltip: context.l10n.ustawieniaTytul,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/ustawienia'),
          ),
          IconButton(
            tooltip: context.l10n.projektyWyloguj,
            icon: const Icon(Icons.logout),
            onPressed: () => wyloguj(context, ref),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            children: [
              ListTile(
                title: Text(context.l10n.projektyZalogowanoJako(izoluj(email))),
              ),
              if (projekty.isLoading && projekty.hasValue)
                const LinearProgressIndicator(),
              Expanded(
                child: switch (projekty) {
                  AsyncValue(:final value?) when value.isEmpty => Center(
                    child: Text(context.l10n.projektyPusto),
                  ),
                  AsyncValue(:final value?) => ListView(
                    children: [
                      for (final projekt in value)
                        ListTile(
                          key: ValueKey(projekt.id),
                          leading: const Icon(Icons.folder_outlined),
                          title: Text(projekt.name),
                          subtitle: Text(
                            context.l10n.projektyRola(projekt.role.name),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.go('/projekty/${projekt.id}'),
                        ),
                    ],
                  ),
                  AsyncError(:final error, isLoading: false) => WidokBledu(
                    tytul: context.l10n.projektyBlad,
                    blad: error,
                    onPonow: () => ref.invalidate(projektyProvider),
                  ),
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

/// Wylogowanie usuwa kopie projektów: na urządzeniu nie zostają dane
/// użytkownika. Jeśli coś w nich czeka na wysłanie, użytkownik najpierw
/// o tym wie i może zrezygnować.
Future<void> wyloguj(BuildContext context, WidgetRef ref) async {
  // Repozytorium tego użytkownika: po wylogowaniu provider da nowe, puste.
  // To dokończy trwające operacje na kopiach, zanim je usunie.
  final repozytorium = ref.read(repozytoriumZadanProvider);
  final oczekujace = await repozytorium.oczekujaceRazem();
  if (oczekujace > 0) {
    if (!context.mounted) return;
    final l10n = context.l10n;
    final potwierdzone = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.projektyWylogowacTytul),
        content: Text(l10n.projektyWylogowacTresc(oczekujace)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.anuluj),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.projektyWyloguj),
          ),
        ],
      ),
    );
    if (potwierdzone != true) return;
  }
  if (!context.mounted) return;
  await ref.read(sesjaProvider.notifier).wyloguj();
  await repozytorium.usunKopie();
}
