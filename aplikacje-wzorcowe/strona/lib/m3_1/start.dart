import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/dane.dart';
import '../m2_4/dane.dart' deferred as laboratorium;
import '../wspolne/aplikacja.dart';
import 'odroczony.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartu())));
}

/// Lista przepisów. Ekran danych z modułu 2.4 (drift, shared_preferences)
/// leży w bibliotece odroczonej: jego kod przeglądarka pobiera dopiero
/// po kliknięciu przycisku.
class EkranStartu extends StatelessWidget {
  const EkranStartu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tytulAplikacji),
        actions: [
          IconButton(
            tooltip: l10n.rozmiarDane,
            icon: const Icon(Icons.storage),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => Odroczony(
                  zaladuj: laboratorium.loadLibrary,
                  buduj: (context) => laboratorium.EkranDanych(),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        children: [
          for (final przepis in przepisy)
            ListTile(
              title: Text(przepis.nazwa),
              subtitle: Text(l10n.adresMinuty(przepis.minuty)),
            ),
        ],
      ),
    );
  }
}
