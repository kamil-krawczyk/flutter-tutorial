import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'dane/api.dart';
import 'ui/aplikacja.dart';
import 'ui/ustawienia/ustawienia.dart';

Future<void> main() async {
  // Wtyczki przed runApp potrzebują połączenia z silnikiem Fluttera,
  // które inaczej utworzyłby dopiero runApp.
  WidgetsFlutterBinding.ensureInitialized();
  final kontener = ProviderContainer(retry: bezPonawiania);
  // Język, motyw i wygląd wczytane przed pierwszą klatką: aplikacja
  // nie mignie domyślnym wyglądem. Błąd odczytu nie blokuje startu.
  try {
    await kontener.read(jezykAplikacjiProvider.future);
    await kontener.read(trybMotywuProvider.future);
    await kontener.read(ustawieniaWygladuProvider.future);
  } on Exception catch (blad) {
    debugPrint('Ustawienia: $blad');
  }
  runApp(
    UncontrolledProviderScope(
      container: kontener,
      child: const AplikacjaTablicy(),
    ),
  );
}
