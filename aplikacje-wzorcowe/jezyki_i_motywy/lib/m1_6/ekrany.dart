import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../m1_2/dziennik.dart';
import '../m1_4/jezyk.dart';
import '../m1_5/izolacja.dart';
import '../wspolne/aplikacja.dart';
import 'adres.dart';
import 'podglad_jezyka.dart';

/// Rama stron z językiem w adresie: strona i pasek wyboru języka pod nią.
class RamaJezykow extends StatelessWidget {
  const RamaJezykow({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final adres = GoRouterState.of(context).uri;
    return Scaffold(
      body: child,
      bottomNavigationBar: BottomAppBar(
        child: Center(
          child: SegmentedButton<String>(
            segments: [
              for (final jezyk in AppLocalizations.supportedLocales)
                ButtonSegment(
                  value: jezyk.languageCode,
                  // Nazwa języka w nim samym: „English”, „العربية”.
                  label: Text(
                    lookupAppLocalizations(jezyk).przelaczNazwaJezyka,
                  ),
                ),
            ],
            selected: {Localizations.localeOf(context).languageCode},
            // Zmiana języka to przejście pod ten sam adres w innym języku.
            onSelectionChanged: (wybrane) =>
                context.go(adresWJezyku(adres, wybrane.single)),
          ),
        ),
      ),
    );
  }
}

/// Strona startowa: skąd aplikacja wzięła język i podgląd innych języków.
class EkranWeb extends ConsumerWidget {
  const EkranWeb({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final aktualny = Localizations.localeOf(context);
    final przegladarka = ref.watch(jezykiSystemuProvider);
    final motyw = Theme.of(context);
    final naglowek = motyw.textTheme.titleSmall?.copyWith(
      color: motyw.colorScheme.primary,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.webTytul)),
      body: ListView(
        children: [
          _Wiersz(l10n.webAdres, GoRouterState.of(context).uri.toString()),
          _Wiersz(l10n.przelaczWybrany, aktualny.toLanguageTag()),
          _Wiersz(
            l10n.webJezykiPrzegladarki,
            przegladarka.map((jezyk) => jezyk.toLanguageTag()).join(', '),
          ),
          ListTile(
            leading: const Icon(Icons.list),
            title: Text(l10n.arbTytul),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/${aktualny.languageCode}/dziennik'),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 4),
            child: Text(l10n.przelaczPodglad, style: naglowek),
          ),
          for (final jezyk in AppLocalizations.supportedLocales)
            if (jezyk.languageCode != aktualny.languageCode)
              PodgladJezyka(jezyk: jezyk, child: const _Probka()),
        ],
      ),
    );
  }
}

/// Strona dla adresu, którego nie zna router.
class EkranBledu extends StatelessWidget {
  const EkranBledu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.webBrakStrony)),
      body: Center(
        child: TextButton(
          onPressed: () => context.go('/'),
          child: Text(l10n.webDoStartu),
        ),
      ),
    );
  }
}

/// Zdarzenie z dziennika w języku najbliższego Localizations.
class _Probka extends StatelessWidget {
  const _Probka();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListTile(
      title: Text(l10n.arbDodalZadania(izoluj(ala.imie), ala.rodzaj.name, 3)),
      subtitle: Text(l10n.przelaczNazwaJezyka),
    );
  }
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
