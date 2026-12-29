import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranWyboru())));
}

/// Pokazuje, skąd wziął się język aplikacji.
class EkranWyboru extends StatelessWidget {
  const EkranWyboru({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final preferowane = WidgetsBinding.instance.platformDispatcher.locales;
    final wymuszony = jezykUruchomienia();
    final wybrany = Localizations.localeOf(context);
    final data = MaterialLocalizations.of(context)
        .formatCompactDate(DateTime(2026, 12, 24));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.wyborTytul)),
      body: ListView(
        children: [
          _Wiersz(l10n.wyborPreferowane, _tagi(preferowane)),
          _Wiersz(
            l10n.wyborWymuszony,
            wymuszony?.toLanguageTag() ?? l10n.wyborBrak,
          ),
          _Wiersz(
            l10n.wyborObslugiwane,
            _tagi(AppLocalizations.supportedLocales),
          ),
          _Wiersz(l10n.wyborWybrany, wybrany.toLanguageTag()),
          _Wiersz(l10n.wyborJezykTekstow, l10n.localeName),
          _Wiersz(l10n.wyborData, data),
        ],
      ),
    );
  }

  /// Języki jako znaczniki BCP 47 (pl-PL), w kolejności z listy.
  static String _tagi(Iterable<Locale> jezyki) =>
      jezyki.map((jezyk) => jezyk.toLanguageTag()).join(', ');
}

class _Wiersz extends StatelessWidget {
  const _Wiersz(this.etykieta, this.wartosc);

  final String etykieta;
  final String wartosc;

  @override
  Widget build(BuildContext context) {
    return ListTile(title: Text(wartosc), subtitle: Text(etykieta));
  }
}
