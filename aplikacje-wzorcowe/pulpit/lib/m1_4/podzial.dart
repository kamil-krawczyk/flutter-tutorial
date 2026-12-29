import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

/// Pionowy uchwyt między listą a edytorem: kursor zmiany szerokości
/// kolumny, przeciąganie zmienia szerokość, dwuklik przywraca domyślną.
class UchwytPodzialu extends StatelessWidget {
  const UchwytPodzialu({
    super.key,
    required this.przesun,
    required this.przywroc,
  });

  final ValueChanged<double> przesun;
  final VoidCallback przywroc;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        // Cały pasek łapie mysz, nie tylko narysowana kreska.
        behavior: HitTestBehavior.opaque,
        // Licz przesunięcie od miejsca wciśnięcia, a nie od chwili, gdy
        // ruch przekroczy próg przeciągania: uchwyt nie zostaje za kursorem.
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragUpdate: (szczegoly) => przesun(szczegoly.delta.dx),
        onDoubleTap: przywroc,
        child: const VerticalDivider(width: 8),
      ),
    );
  }
}
