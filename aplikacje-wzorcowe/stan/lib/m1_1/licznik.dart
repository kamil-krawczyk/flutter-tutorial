import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'cel.dart';
import 'postep.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranLicznika())),
  );
}

class EkranLicznika extends ConsumerWidget {
  const EkranLicznika({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Efekt uboczny: SnackBar w chwili osiągnięcia celu.
    ref.listen(celOsiagnietyProvider, (poprzednio, osiagniety) {
      if (osiagniety) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.refCelOsiagniety)));
      }
    });

    // Wartości do wyświetlenia: ekran przebuduje się, gdy któraś się zmieni.
    final zrobione = ref.watch(zrobioneProvider);
    final cel = ref.watch(celProvider);
    final postep = ref.watch(postepProvider);

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.refTytul)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.l10n.refPostep(zrobione, cel),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 16),
              LinearProgressIndicator(value: postep),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    // Zdarzenie: ref.read, bo nie chcemy nasłuchiwać.
                    onPressed: zrobione > 0
                        ? () => ref.read(zrobioneProvider.notifier).cofnij()
                        : null,
                    icon: const Icon(Icons.undo),
                    label: Text(context.l10n.refCofnij),
                  ),
                  const SizedBox(width: 16),
                  FilledButton.icon(
                    onPressed: () =>
                        ref.read(zrobioneProvider.notifier).dodaj(),
                    icon: const Icon(Icons.check),
                    label: Text(context.l10n.refDodaj),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
