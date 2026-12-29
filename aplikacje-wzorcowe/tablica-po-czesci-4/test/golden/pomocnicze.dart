import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/l10n/app_localizations.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/aplikacja.dart';
import 'package:tablica/ui/ustawienia/ustawienia.dart';
import 'package:tablica/ui/ustawienia/wyglad.dart';
import 'package:tablica/wspolne/pseudo.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';
import 'fonty.dart';

/// Goldeny zależą od systemu, więc każdy ma swój katalog (moduł 2.7).
final katalog = 'goldeny/${Platform.operatingSystem}';

/// Bez katalogu dla tego systemu testy są pomijane, chyba że właśnie
/// tworzysz goldeny (--update-goldens).
final brakGoldenow =
    !autoUpdateGoldenFiles && !Directory('test/golden/$katalog').existsSync();

/// Uruchamia aplikację pod [adres] (z zalogowaną Alą), w języku systemu
/// [jezyk], z zapisanym trybem i wyglądem. Motywy mają zapasowy krój
/// arabski; same kroje ładuje wczytajFonty.
Future<void> pokaz(
  WidgetTester tester, {
  required String adres,
  required Size rozmiar,
  String jezyk = 'pl',
  ThemeMode tryb = ThemeMode.light,
  Wyglad wyglad = const Wyglad(),
  bool pseudo = false,
  bool zalogowana = true,
}) async {
  tester.view
    ..physicalSize = rozmiar
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher
    ..localesTestValue = [Locale(jezyk)]
    ..defaultRouteNameTestValue = adres;
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  // Wybór z poprzedniego uruchomienia, jak u użytkownika.
  final preferencje = SharedPreferencesAsync();
  await preferencje.setString(TrybMotywu.klucz, tryb.name);
  await preferencje.setString(UstawieniaWygladu.klucz, wyglad.doJson());

  final serwer = AtrapaSerwera()
    ..dodajZadanie('Kupić mleko', zrobione: true)
    ..dodajZadanie('Zapłacić za prąd');
  final kontener = ProviderContainer.test(
    retry: bezPonawiania,
    overrides: [
      polaczenieTestowe(serwer.obsluz),
      bazaTestowa(),
      motywyProvider.overrideWith((ref) => zFontamiTestu(motywy(ref))),
    ],
  );
  await kontener.read(trybMotywuProvider.future);
  await kontener.read(ustawieniaWygladuProvider.future);
  if (zalogowana) {
    await kontener
        .read(sesjaProvider.notifier)
        .zaloguj('ala@example.com', AtrapaSerwera.haslo);
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: kontener,
      child: AplikacjaTablicy(
        delegaty: pseudo
            ? const [PseudoDelegat(), ...GlobalMaterialLocalizations.delegates]
            : AppLocalizations.localizationsDelegates,
      ),
    ),
  );
  // Także koniec animacji motywu: inaczej zdjęcie starego (moduł 2.7).
  await tester.pumpAndSettle();
}
