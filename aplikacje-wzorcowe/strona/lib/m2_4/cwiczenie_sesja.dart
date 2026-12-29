import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../wspolne/aplikacja.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranWizyt())));
}

/// Klucz licznika, ten sam w obu magazynach.
const kluczWizyt = 'wizyty';

/// Zwiększa licznik w magazynie i zwraca nową wartość.
int policz(web.Storage magazyn) {
  final wizyty = int.parse(magazyn.getItem(kluczWizyt) ?? '0') + 1;
  magazyn.setItem(kluczWizyt, '$wizyty');
  return wizyty;
}

/// Liczy uruchomienia strony w localStorage i w sessionStorage.
class EkranWizyt extends StatefulWidget {
  const EkranWizyt({super.key});

  @override
  State<EkranWizyt> createState() => _EkranWizytState();
}

class _EkranWizytState extends State<EkranWizyt> {
  final _wszystkie = policz(web.window.localStorage);
  final _wKarcie = policz(web.window.sessionStorage);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.daneTytul)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(l10n.daneWizyty(_wszystkie, _wKarcie)),
      ),
    );
  }
}
