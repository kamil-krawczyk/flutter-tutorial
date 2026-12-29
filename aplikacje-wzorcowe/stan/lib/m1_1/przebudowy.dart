import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'cel.dart';
import 'postep.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranPrzebudow())),
  );
}

/// Ekran nie obserwuje niczego, więc kliknięcia go nie przebudowują.
class EkranPrzebudow extends StatelessWidget {
  const EkranPrzebudow({super.key});

  @override
  Widget build(BuildContext context) {
    debugPrint('build: EkranPrzebudow');
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.refTytul),
        actions: [
          // Consumer: mały fragment, który obserwuje provider.
          Consumer(
            builder: (context, ref, child) {
              debugPrint('build: Consumer z pucharem');
              final osiagniety = ref.watch(celOsiagnietyProvider);
              if (!osiagniety) return const SizedBox.shrink();
              return Tooltip(
                message: context.l10n.refCelOsiagniety,
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: Icon(Icons.emoji_events),
                ),
              );
            },
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              KartaPostepu(),
              SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  PrzyciskCofnij(),
                  SizedBox(width: 16),
                  PrzyciskDodaj(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Stan lokalny (sposób wyświetlania) w setState, stan wspólny w ref.watch.
class KartaPostepu extends ConsumerStatefulWidget {
  const KartaPostepu({super.key});

  @override
  ConsumerState<KartaPostepu> createState() => _KartaPostepuState();
}

class _KartaPostepuState extends ConsumerState<KartaPostepu> {
  var _procenty = false;

  @override
  Widget build(BuildContext context) {
    debugPrint('build: KartaPostepu');
    final zrobione = ref.watch(zrobioneProvider);
    final cel = ref.watch(celProvider);
    final postep = ref.watch(postepProvider);
    return Column(
      children: [
        Text(
          _procenty
              ? context.l10n.refProcent(postep)
              : context.l10n.refPostep(zrobione, cel),
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 16),
        LinearProgressIndicator(value: postep),
        const SizedBox(height: 8),
        SwitchListTile(
          title: Text(context.l10n.refPokazProcenty),
          value: _procenty,
          onChanged: (wartosc) => setState(() => _procenty = wartosc),
        ),
      ],
    );
  }
}

/// Obserwuje tylko to, czy licznik jest większy od zera.
class PrzyciskCofnij extends ConsumerWidget {
  const PrzyciskCofnij({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    debugPrint('build: PrzyciskCofnij');
    final moznaCofnac = ref.watch(zrobioneProvider.select((n) => n > 0));
    return OutlinedButton.icon(
      onPressed: moznaCofnac
          ? () => ref.read(zrobioneProvider.notifier).cofnij()
          : null,
      icon: const Icon(Icons.undo),
      label: Text(context.l10n.refCofnij),
    );
  }
}

/// Nie obserwuje niczego: ref.read tylko w obsłudze kliknięcia.
class PrzyciskDodaj extends ConsumerWidget {
  const PrzyciskDodaj({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    debugPrint('build: PrzyciskDodaj');
    return FilledButton.icon(
      onPressed: () => ref.read(zrobioneProvider.notifier).dodaj(),
      icon: const Icon(Icons.check),
      label: Text(context.l10n.refDodaj),
    );
  }
}
