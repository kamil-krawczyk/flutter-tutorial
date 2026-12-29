import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'dane/api.dart';
import 'ui/aplikacja.dart';
import 'ui/ustawienia/ustawienia.dart';
import 'web/przegladarka.dart';
import 'web/rama_web.dart';

/// Tablica w przeglądarce (web 4.1). Desktop: lib/main_pulpit.dart.
Future<void> main() async {
  // Przed wszystkim innym: silnik czyta adres startowy przy pierwszej trasie.
  final jezykZAdresu = uzyjAdresowZJezykiem();
  // Wtyczki przed runApp potrzebują połączenia z silnikiem Fluttera,
  // które inaczej utworzyłby dopiero runApp.
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    UncontrolledProviderScope(
      container: await kontenerAplikacji(jezykZAdresu: jezykZAdresu),
      child: const AplikacjaTablicy(rama: ramaWeb),
    ),
  );
  unawaited(zarejestrujSerwisWorker());
}

/// Kontener providerów z wczytanymi ustawieniami. Wspólny dla aplikacji
/// webowej i desktopowej (lib/main_pulpit.dart). [jezykZAdresu] wygrywa
/// z zapisanym wyborem, ale tylko w tej karcie: link niesie język.
Future<ProviderContainer> kontenerAplikacji({String? jezykZAdresu}) async {
  final kontener = ProviderContainer(
    retry: bezPonawiania,
    overrides: [
      if (jezykZAdresu != null)
        jezykAplikacjiProvider.overrideWith(
          () => JezykZAdresu(Locale(jezykZAdresu)),
        ),
    ],
  );
  // Język, motyw i wygląd wczytane przed pierwszą klatką: aplikacja
  // nie mignie domyślnym wyglądem. Błąd odczytu nie blokuje startu.
  try {
    await kontener.read(jezykAplikacjiProvider.future);
    await kontener.read(trybMotywuProvider.future);
    await kontener.read(ustawieniaWygladuProvider.future);
  } on Exception catch (blad) {
    debugPrint('Ustawienia: $blad');
  }
  return kontener;
}
