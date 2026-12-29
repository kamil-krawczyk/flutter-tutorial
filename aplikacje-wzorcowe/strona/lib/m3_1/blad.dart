import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/dane.dart';
import '../wspolne/aplikacja.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranBledu())));
}

/// Najkrótszy przepis spośród tych, które trwają najwyżej [minuty].
/// Błąd celowy: gdy żaden nie pasuje, reduce rzuca StateError.
Przepis najszybszy(int minuty) => przepisy
    .where((przepis) => przepis.minuty <= minuty)
    .reduce((a, b) => a.minuty <= b.minuty ? a : b);

/// Przycisk, który w buildzie release kończy się błędem w konsoli.
class EkranBledu extends StatelessWidget {
  const EkranBledu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tytulAplikacji)),
      body: Center(
        child: FilledButton(
          onPressed: () =>
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(najszybszy(20).nazwa))),
          child: Text(l10n.rozmiarNajszybszy(20)),
        ),
      ),
    );
  }
}
