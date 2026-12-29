import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../m1_2/dziennik.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'magazyn_tekstow.dart';
import 'paczka_tekstow.dart';
import 'zdalne_lokalizacje.dart';
import 'zdalny_delegat.dart';

/// Katalog paczek tekstów (--dart-define=SERWER_TEKSTOW=…).
const adresTekstow = String.fromEnvironment(
  'SERWER_TEKSTOW',
  defaultValue: 'http://localhost:8801/teksty/v$formatPaczki/',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: SharedPreferencesWithCacheOptions(
      allowList: MagazynTekstow.kluczePamieci,
    ),
  );
  final magazyn = MagazynTekstow(
    adres: Uri.parse(adresTekstow),
    klient: http.Client(),
    preferencje: preferencje,
  );
  runApp(ProviderScope(child: AplikacjaZSerwera(magazyn: magazyn)));
}

/// Rama przykładu: zamiast AppLocalizations.delegate ZdalnyDelegat.
class AplikacjaZSerwera extends StatelessWidget {
  const AplikacjaZSerwera({super.key, required this.magazyn});

  final MagazynTekstow magazyn;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: [
        ZdalnyDelegat(magazyn),
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: jezykUruchomienia(),
      localeListResolutionCallback: wybierzJezyk,
      debugShowCheckedModeBanner: false,
      home: const EkranZSerwera(),
    );
  }
}

/// Skąd pochodzą teksty i które z nich nadpisał serwer.
class EkranZSerwera extends StatelessWidget {
  const EkranZSerwera({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final paczka = switch (l10n) {
      ZdalneLokalizacje(:final paczka) => paczka,
      _ => null,
    };
    Widget zdarzenie(String tekst, String klucz) => Card(
      child: ListTile(
        title: Text(tekst),
        subtitle: Text(
          l10n.serwerPochodzenie(
            klucz,
            paczka != null && paczka.ma(klucz) ? 'serwer' : 'wbudowany',
          ),
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.serwerTytul)),
      body: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.cloud_download_outlined),
              title: Text(
                l10n.serwerZrodlo(
                  paczka?.zrodlo.name ?? 'wbudowane',
                  paczka?.wersja ?? 0,
                ),
              ),
              subtitle: paczka == null
                  ? null
                  : Text(l10n.serwerOdrzucone(paczka.odrzucone.length)),
            ),
          ),
          zdarzenie(l10n.serwerPowitanie, 'serwerPowitanie'),
          zdarzenie(
            l10n.arbDodalZadania(ala.imie, ala.rodzaj.name, 3),
            'arbDodalZadania',
          ),
          zdarzenie(
            l10n.arbZamknalProjekt(olek.imie, olek.rodzaj.name, 'Strona'),
            'arbZamknalProjekt',
          ),
        ],
      ),
    );
  }
}
