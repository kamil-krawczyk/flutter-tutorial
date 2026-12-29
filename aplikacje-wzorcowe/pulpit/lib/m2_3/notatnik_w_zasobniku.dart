import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_1/okno.dart' show oknoProvider;
import '../m1_1/preferencje.dart';
import '../m1_2/notatnik_z_menu.dart';
import '../m1_5/upuszczanie.dart';
import '../m2_1/notatnik_z_plikami.dart';
import '../m2_1/ostatnie.dart';
import '../m2_2/autozapis.dart';
import 'drugi_widok.dart';
import 'ikona_zasobnika.dart';
import 'zasobnik.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {OstatnioOtwierane.klucz},
    ),
  );
  final dane = await getApplicationSupportDirectory();
  final kontener = ProviderContainer(
    overrides: [
      preferencjeProvider.overrideWithValue(preferencje),
      plikSesjiProvider.overrideWithValue(File('${dane.path}/sesja.json')),
    ],
  );
  await przywrocSesje(kontener);
  // Chowaj okno tylko wtedy, gdy jest ikona, z której można je przywrócić.
  final okno = kontener.read(oknoProvider);
  if (okno != null && kontener.read(ikonaZasobnikaProvider) != null) {
    chowajPrzyZamknieciu(okno);
  }
  runApp(
    UncontrolledProviderScope(
      container: kontener,
      child: const AplikacjaNotatnika(
        ekran: Zasobnik(
          child: UpuszczaniePlikow(
            child: ZDrugimWidokiem(child: EkranPlikow()),
          ),
        ),
      ),
    ),
  );
}
