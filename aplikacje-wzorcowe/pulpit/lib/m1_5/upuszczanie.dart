import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/notatnik.dart';
import '../wspolne/aplikacja.dart';
import 'pliki.dart';

/// Przyjmuje pliki przeciągnięte z Findera albo menedżera plików i otwiera
/// je jako notatki. Gdy plik jest nad oknem, pokazuje podpowiedź.
class UpuszczaniePlikow extends ConsumerStatefulWidget {
  const UpuszczaniePlikow({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<UpuszczaniePlikow> createState() => _UpuszczaniePlikowState();
}

class _UpuszczaniePlikowState extends ConsumerState<UpuszczaniePlikow> {
  var _nadOknem = false;

  Future<void> _upusc(DropDoneDetails szczegoly) async {
    final wynik = await wczytajUpuszczone(szczegoly.files);
    if (!mounted) return;
    wynik.teksty.forEach(ref.read(notatnikProvider.notifier).otworz);
    if (wynik.pominiete.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.przeciagnijPominiete(
              wynik.pominiete.length,
              wynik.pominiete.join(', '),
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final motyw = Theme.of(context);
    return DropTarget(
      // Pakiet wysyła zdarzenia także wtedy, gdy ekran przykrywa dialog.
      enable: ModalRoute.of(context)?.isCurrent ?? true,
      onDragEntered: (_) => setState(() => _nadOknem = true),
      onDragExited: (_) => setState(() => _nadOknem = false),
      onDragDone: _upusc,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_nadOknem)
            IgnorePointer(
              child: ColoredBox(
                color: motyw.colorScheme.primary.withValues(alpha: 0.12),
                child: Center(
                  child: Text(
                    context.l10n.przeciagnijUpusc,
                    style: motyw.textTheme.headlineSmall,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
