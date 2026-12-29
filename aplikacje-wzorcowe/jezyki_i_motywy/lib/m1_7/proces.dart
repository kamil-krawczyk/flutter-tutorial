import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranProcesu())));
}

/// Przykładowe dane: ile tekstów czeka na tłumaczenie w każdym języku.
const brakiPrzykladowe = {'pl': 0, 'en': 1, 'ar': 3};

/// Języki projektu i stan ich tłumaczeń.
class EkranProcesu extends StatelessWidget {
  const EkranProcesu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.procesTytul)),
      body: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          for (final MapEntry(key: kod, value: braki)
              in brakiPrzykladowe.entries)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      title: Text(
                        lookupAppLocalizations(Locale(kod)).przelaczNazwaJezyka,
                      ),
                      subtitle: Text(l10n.procesBrakuje(braki)),
                    ),
                    // Przyciski w rzędzie, a gdy się nie mieszczą, w kolumnie.
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      overflowAlignment: OverflowBarAlignment.end,
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: () {},
                          child: Text(l10n.procesOdrzuc),
                        ),
                        TextButton(
                          onPressed: () {},
                          child: Text(l10n.procesSzkic),
                        ),
                        FilledButton(
                          onPressed: braki == 0 ? null : () {},
                          child: Text(l10n.procesWyslij),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
