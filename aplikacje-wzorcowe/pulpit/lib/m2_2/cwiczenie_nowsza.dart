import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'sesja.dart';

/// Po pierwszej klatce mówi użytkownikowi, że sesji z nowszej wersji
/// aplikacji ta wersja nie wczyta ani nie nadpisze.
class OstrzezenieSesji extends StatefulWidget {
  const OstrzezenieSesji({
    super.key,
    required this.odczyt,
    required this.child,
  });

  final OdczytSesji odczyt;
  final Widget child;

  @override
  State<OstrzezenieSesji> createState() => _OstrzezenieSesjiState();
}

class _OstrzezenieSesjiState extends State<OstrzezenieSesji> {
  @override
  void initState() {
    super.initState();
    if (widget.odczyt case NowszaWersja(:final wersja)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.daneNowszaSesja(wersja))),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
