import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

/// Tytuł karty przeglądarki dla jednej strony: „Zupa dyniowa – Przepisy”.
///
/// Widget Title ustawia tytuł tylko wtedy, gdy powstaje albo gdy zmienia się
/// jego tekst. Dlatego wstawiamy go tylko na stronie, która jest na wierzchu:
/// gdy strona wraca na wierzch (Wstecz), Title powstaje od nowa i ustawia
/// jej tytuł ponownie.
class TytulStrony extends StatelessWidget {
  const TytulStrony({super.key, required this.tytul, required this.child});

  final String tytul;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!(ModalRoute.isCurrentOf(context) ?? true)) return child;
    final l10n = context.l10n;
    return Title(
      title: l10n.adresTytulKarty(tytul, l10n.tytulAplikacji),
      color: ColorScheme.of(context).primary,
      child: child,
    );
  }
}
