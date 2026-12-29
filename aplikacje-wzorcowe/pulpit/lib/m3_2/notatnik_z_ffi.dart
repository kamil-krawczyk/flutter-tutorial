import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../m1_1/okno.dart' show oknoProvider;
import '../m1_1/preferencje.dart';
import '../m1_5/upuszczanie.dart';
import '../m2_1/notatnik_z_plikami.dart';
import '../m2_1/ostatnie.dart';
import '../m2_1/pliki_notatnika.dart';
import '../m2_2/autozapis.dart';
import '../m2_3/drugi_widok.dart';
import '../m2_3/ikona_zasobnika.dart';
import '../m2_3/zasobnik.dart';
import '../m3_1/akcent.dart';
import '../m3_1/zakladki.dart';
import 'pasek_stanu.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {OstatnioOtwierane.klucz, ZakladkiPlikow.klucz},
    ),
  );
  final dane = await getApplicationSupportDirectory();
  final kontener = ProviderContainer(
    overrides: [
      preferencjeProvider.overrideWithValue(preferencje),
      plikSesjiProvider.overrideWithValue(File('${dane.path}/sesja.json')),
      plikiNotatnikaProvider.overrideWith(PlikiZZakladkami.new),
    ],
  );
  await przywrocSesje(kontener);
  // Akcent przed pierwszą klatką: okno od razu w kolorach systemu.
  // Bez słuchacza Riverpod wstrzymałby strumień i future by nie wróciło.
  kontener.listen(akcentSystemuProvider, (_, _) {});
  await kontener.read(akcentSystemuProvider.future);
  final okno = kontener.read(oknoProvider);
  if (okno != null && kontener.read(ikonaZasobnikaProvider) != null) {
    chowajPrzyZamknieciu(okno);
  }
  runApp(
    UncontrolledProviderScope(
      container: kontener,
      child: const NotatnikZAkcentem(
        ekran: Zasobnik(
          child: UpuszczaniePlikow(
            child: ZDrugimWidokiem(child: ZPaskiemStanu(child: EkranPlikow())),
          ),
        ),
      ),
    ),
  );
}
