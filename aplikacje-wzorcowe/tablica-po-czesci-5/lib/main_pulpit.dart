import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'dane/preferencje.dart';
import 'main.dart' show kontenerAplikacji;
import 'pulpit/okno.dart';
import 'pulpit/rama.dart';
import 'pulpit/zasobnik.dart';
import 'ui/aplikacja.dart';

/// Tablica jako aplikacja desktopowa: flutter run -d macos -t lib/main_pulpit.dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final kontener = await kontenerAplikacji();
  final okno = kontener.read(oknoProvider);
  if (okno != null) {
    await przygotujOkno(okno, kontener.read(preferencjeProvider));
    // Chowaj okno tylko wtedy, gdy jest ikona, z której można je przywrócić.
    if (kontener.read(ikonaZasobnikaProvider) != null) {
      chowajPrzyZamknieciu(okno);
    }
  }
  runApp(
    UncontrolledProviderScope(
      container: kontener,
      child: const AplikacjaTablicy(rama: ramaPulpitu),
    ),
  );
}
