import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/geometria.dart';
import 'package:pulpit/m1_1/preferencje.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferencesWithCache> preferencjeOkna() =>
    SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {GeometriaOkna.klucz},
      ),
    );

void main() {
  test('geometria przeżywa „ponowne uruchomienie”', () async {
    final preferencje = await preferencjeOkna();
    ProviderContainer uruchomienie() => ProviderContainer.test(
      overrides: [preferencjeProvider.overrideWithValue(preferencje)],
    );
    const tresc = Rect.fromLTWH(100, 80, 1000, 700);

    final pierwsze = uruchomienie();
    expect(pierwsze.read(geometriaOknaProvider), isNull);
    await pierwsze.read(geometriaOknaProvider.notifier).zapamietaj(tresc);

    // Nowy kontener to jak nowe uruchomienie: stan tylko z preferencji.
    expect(uruchomienie().read(geometriaOknaProvider), tresc);
  });

  test('uszkodzony zapis to brak geometrii, a nie wyjątek', () async {
    final preferencje = await preferencjeOkna();
    await preferencje.setStringList(GeometriaOkna.klucz, ['10', 'x', '3']);
    final kontener = ProviderContainer.test(
      overrides: [preferencjeProvider.overrideWithValue(preferencje)],
    );
    expect(kontener.read(geometriaOknaProvider), isNull);
  });
}
