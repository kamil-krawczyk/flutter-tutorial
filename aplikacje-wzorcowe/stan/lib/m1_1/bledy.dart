import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'cel.dart';
import 'postep.dart';

// Celowo błędne widgety: kompilują się, ale działają źle.

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranBledow())));
}

class EkranBledow extends StatelessWidget {
  const EkranBledow({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.refTytul)),
      body: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ZleReadWBuild(),
            SizedBox(height: 32),
            ZleListenWZdarzeniu(),
            SizedBox(height: 32),
            ZleWatchWZdarzeniu(),
          ],
        ),
      ),
    );
  }
}

/// Błąd 1: ref.read w build. Widget nie dowie się o zmianie licznika.
class ZleReadWBuild extends ConsumerWidget {
  const ZleReadWBuild({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zrobione = ref.read(zrobioneProvider); // ❌ powinno być ref.watch
    final cel = ref.read(celProvider);
    return Column(
      children: [
        Text(context.l10n.refPostep(zrobione, cel)),
        FilledButton(
          onPressed: () => ref.read(zrobioneProvider.notifier).dodaj(),
          child: Text(context.l10n.refDodaj),
        ),
      ],
    );
  }
}

/// Błąd 2: ref.listen w obsłudze zdarzenia. W trybie debug: asercja.
class ZleListenWZdarzeniu extends ConsumerWidget {
  const ZleListenWZdarzeniu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FilledButton(
      onPressed: () {
        ref.read(zrobioneProvider.notifier).dodaj();
        // ❌ listen należy do build, nie do obsługi kliknięcia
        ref.listen(celOsiagnietyProvider, (poprzednio, osiagniety) {});
      },
      child: Text(context.l10n.refDodaj),
    );
  }
}

/// Błąd 3: ref.watch w obsłudze zdarzenia. Widget nie pokazuje licznika,
/// a mimo to przebudowuje się po każdym kliknięciu.
class ZleWatchWZdarzeniu extends ConsumerWidget {
  const ZleWatchWZdarzeniu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    debugPrint('build: ZleWatchWZdarzeniu');
    return FilledButton(
      onPressed: () {
        // ❌ watch poza build: dopisuje widget do obserwatorów licznika
        final cel = ref.watch(celProvider);
        if (ref.watch(zrobioneProvider) < cel) {
          ref.read(zrobioneProvider.notifier).dodaj();
        }
      },
      child: Text(context.l10n.refDodaj),
    );
  }
}
