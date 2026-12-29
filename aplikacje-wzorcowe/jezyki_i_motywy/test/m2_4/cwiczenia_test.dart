import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_1/anatomia.dart';
import 'package:jezyki_i_motywy/m2_4/cwiczenie_kontrast.dart';
import 'package:jezyki_i_motywy/m2_4/kontrast.dart';
import 'package:jezyki_i_motywy/m2_4/paleta.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('ćwiczenie 1: jaśniejszy niebieski w wariancie tonalSpot', () {
    final jasny = kolorZTekstu('#A9C7FF')!;
    double odcien(Color k) => Hct.fromInt(k.toARGB32()).hue;
    expect((odcien(jasny) - odcien(kolorZrodlowy)).abs(), lessThan(1));
    String primary(Color k, DynamicSchemeVariant w) => szesnastkowo(
      ColorScheme.fromSeed(seedColor: k, dynamicSchemeVariant: w).primary,
    );
    const tonalSpot = DynamicSchemeVariant.tonalSpot;
    expect(primary(kolorZrodlowy, tonalSpot), '#3F5F90');
    expect(primary(jasny, tonalSpot), '#405F90');
    // W wariancie fidelity kolor źródłowy trafia do primaryContainer.
    expect(
      szesnastkowo(
        ColorScheme.fromSeed(
          seedColor: jasny,
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        ).primaryContainer,
      ),
      '#A9C7FF',
    );
  });

  test('ćwiczenie 2: copyWith(primary:) nie przelicza onPrimary', () {
    final zolty = paletaAkcentow['zolty']!;
    final zly = ColorScheme.fromSeed(seedColor: kolorZrodlowy)
        .copyWith(primary: zolty);
    expect(zly.onPrimary, const Color(0xFFFFFFFF));
    expect(kontrast(zly.onPrimary, zly.primary), closeTo(1.66, 0.005));
    expect(slabeKontrasty(zly).map((p) => p.$1.nazwa), [
      'primary / surface',
      'onPrimary / primary',
    ]);
    final dobry = ColorScheme.fromSeed(seedColor: zolty);
    expect(slabeKontrasty(dobry), isEmpty);
  });

  test('ćwiczenie 3: najniższy czytelny poziom kontrastu', () {
    const fidelity = DynamicSchemeVariant.fidelity;
    expect(najnizszyCzytelnyKontrast(kolorZTekstu('#33FFDD')!, fidelity), 0.5);
    expect(najnizszyCzytelnyKontrast(kolorZrodlowy, fidelity), 0);
    expect(
      najnizszyCzytelnyKontrast(
        kolorZTekstu('#33FFDD')!,
        DynamicSchemeVariant.tonalSpot,
      ),
      0,
    );
  });
}
