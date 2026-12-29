import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'zadanie.dart';
import 'zadania.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranZadan())));
}

class EkranZadan extends StatelessWidget {
  const EkranZadan({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.notifierTytul),
        actions: const [PrzyciskUsunZrobione()],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: const Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                PoleNowegoZadania(),
                SizedBox(height: 16),
                WyborFiltra(),
                SizedBox(height: 8),
                Pozostalo(),
                Expanded(child: ListaZadan()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pole i przycisk dodawania. Kontroler i ostatni wynik to stan lokalny.
class PoleNowegoZadania extends ConsumerStatefulWidget {
  const PoleNowegoZadania({super.key});

  @override
  ConsumerState<PoleNowegoZadania> createState() => _PoleNowegoZadaniaState();
}

class _PoleNowegoZadaniaState extends ConsumerState<PoleNowegoZadania> {
  final _kontroler = TextEditingController();
  WynikDodania? _wynik;

  @override
  void dispose() {
    _kontroler.dispose();
    super.dispose();
  }

  void _dodaj() {
    final wynik = ref.read(zadaniaProvider.notifier).dodaj(_kontroler.text);
    if (wynik is Dodano) _kontroler.clear();
    setState(() => _wynik = wynik);
  }

  @override
  Widget build(BuildContext context) {
    final blad = switch (_wynik) {
      null || Dodano() => null,
      PustyTytul() => context.l10n.notifierBladPusty,
      Duplikat(:final tytul) => context.l10n.notifierBladDuplikat(tytul),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: _kontroler,
            decoration: InputDecoration(
              labelText: context.l10n.notifierNoweZadanie,
              errorText: blad,
            ),
            onSubmitted: (_) => _dodaj(),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
          onPressed: _dodaj,
          icon: const Icon(Icons.add),
          label: Text(context.l10n.notifierDodaj),
        ),
      ],
    );
  }
}

class WyborFiltra extends ConsumerWidget {
  const WyborFiltra({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filtr = ref.watch(filtrProvider);
    return SegmentedButton<Filtr>(
      segments: [
        ButtonSegment(
          value: Filtr.wszystkie,
          label: Text(context.l10n.notifierFiltrWszystkie),
        ),
        ButtonSegment(
          value: Filtr.aktywne,
          label: Text(context.l10n.notifierFiltrAktywne),
        ),
        ButtonSegment(
          value: Filtr.zrobione,
          label: Text(context.l10n.notifierFiltrZrobione),
        ),
      ],
      selected: {filtr},
      onSelectionChanged: (wybrane) =>
          ref.read(filtrProvider.notifier).ustaw(wybrane.single),
    );
  }
}

class Pozostalo extends ConsumerWidget {
  const Pozostalo({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pozostalo = ref.watch(pozostaloProvider);
    return Text(
      context.l10n.notifierPozostalo(pozostalo),
      style: Theme.of(context).textTheme.titleMedium,
    );
  }
}

class ListaZadan extends ConsumerWidget {
  const ListaZadan({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zadania = ref.watch(widoczneZadaniaProvider);
    if (zadania.isEmpty) {
      return Center(child: Text(context.l10n.notifierPusto));
    }
    return ListView.builder(
      itemCount: zadania.length,
      itemBuilder: (context, i) =>
          WierszZadania(key: ValueKey(zadania[i].id), zadanie: zadania[i]),
    );
  }
}

class WierszZadania extends ConsumerWidget {
  const WierszZadania({super.key, required this.zadanie});

  final Zadanie zadanie;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motyw = Theme.of(context);
    return CheckboxListTile(
      controlAffinity: ListTileControlAffinity.leading,
      value: zadanie.zrobione,
      onChanged: (_) => ref.read(zadaniaProvider.notifier).przelacz(zadanie.id),
      title: Text(
        zadanie.tytul,
        style: zadanie.zrobione
            ? motyw.textTheme.bodyLarge?.copyWith(
                decoration: TextDecoration.lineThrough,
                color: motyw.colorScheme.onSurfaceVariant,
              )
            : null,
      ),
      secondary: IconButton(
        tooltip: context.l10n.notifierUsun,
        icon: const Icon(Icons.delete_outline),
        onPressed: () => ref.read(zadaniaProvider.notifier).usun(zadanie.id),
      ),
    );
  }
}

class PrzyciskUsunZrobione extends ConsumerWidget {
  const PrzyciskUsunZrobione({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saZrobione = ref.watch(
      zadaniaProvider.select((zadania) => zadania.any((z) => z.zrobione)),
    );
    return IconButton(
      tooltip: context.l10n.notifierUsunZrobione,
      icon: const Icon(Icons.delete_sweep_outlined),
      onPressed: saZrobione
          ? () => ref.read(zadaniaProvider.notifier).usunZrobione()
          : null,
    );
  }
}
