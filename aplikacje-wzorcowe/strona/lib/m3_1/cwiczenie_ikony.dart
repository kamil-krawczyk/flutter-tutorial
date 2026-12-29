import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/dane.dart';
import '../wspolne/aplikacja.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranKategorii())),
  );
}

/// Kategoria przepisu, tak jak mogłaby przyjść z serwera.
const kategorie = {
  'zupa-dyniowa': 'zupa',
  'placki-z-cukinii': 'danie',
  'risotto-z-pieczarkami': 'danie',
};

/// Ikona kategorii. Każda gałąź to stała z Icons, więc build widzi,
/// których znaków potrzebuje, i zostawia je w przyciętej czcionce.
IconData ikonaKategorii(String? kategoria) => switch (kategoria) {
  'zupa' => Icons.soup_kitchen,
  'deser' => Icons.cake,
  _ => Icons.restaurant,
};

class EkranKategorii extends StatelessWidget {
  const EkranKategorii({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.tytulAplikacji)),
      body: ListView(
        children: [
          for (final przepis in przepisy)
            ListTile(
              leading: Icon(ikonaKategorii(kategorie[przepis.id])),
              title: Text(przepis.nazwa),
            ),
        ],
      ),
    );
  }
}
