import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/notatnik.dart';
import '../m1_4/lista_myszy.dart';
import '../wspolne/aplikacja.dart';

/// Lista notatek z filtrem, której kolejność zmienia się przeciąganiem.
class ListaPrzeciagana extends ConsumerWidget {
  const ListaPrzeciagana({super.key, required this.filtr});

  final String filtr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stan = ref.watch(notatnikProvider);
    final szukany = filtr.toLowerCase();
    return ListView(
      children: [
        for (final (i, notatka) in stan.notatki.indexed)
          if (notatka.tekst.toLowerCase().contains(szukany))
            PrzeciaganaPozycja(
              // Klucz wiąże stan pozycji z notatką, nie z miejscem na liście.
              key: ValueKey(notatka.numer),
              indeks: i,
              notatka: notatka,
              wybrana: i == stan.wybrana,
            ),
      ],
    );
  }
}

/// Pozycja, którą można chwycić (Draggable) i na którą można upuścić inną
/// pozycję (DragTarget). Dane przeciągania to indeks notatki.
class PrzeciaganaPozycja extends ConsumerWidget {
  const PrzeciaganaPozycja({
    super.key,
    required this.indeks,
    required this.notatka,
    required this.wybrana,
  });

  final int indeks;
  final Notatka notatka;
  final bool wybrana;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pozycja = PozycjaNotatki(
      indeks: indeks,
      notatka: notatka,
      wybrana: wybrana,
    );
    return DragTarget<int>(
      onWillAcceptWithDetails: (szczegoly) => szczegoly.data != indeks,
      onAcceptWithDetails: (szczegoly) =>
          ref.read(notatnikProvider.notifier).przenies(szczegoly.data, indeks),
      builder: (context, kandydaci, odrzuceni) {
        final z = kandydaci.firstOrNull;
        final linia = BorderSide(
          color: Theme.of(context).colorScheme.primary,
          width: 2,
        );
        return DecoratedBox(
          // Linia pokazuje, gdzie trafi notatka: nad pozycją, gdy idzie
          // w górę listy, pod nią, gdy idzie w dół.
          decoration: BoxDecoration(
            border: Border(
              top: z != null && z > indeks ? linia : BorderSide.none,
              bottom: z != null && z < indeks ? linia : BorderSide.none,
            ),
          ),
          child: Draggable<int>(
            data: indeks,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            feedback: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  notatka.nazwa ?? context.l10n.menuBezNazwy(notatka.numer),
                ),
              ),
            ),
            childWhenDragging: Opacity(opacity: 0.4, child: pozycja),
            child: pozycja,
          ),
        );
      },
    );
  }
}
