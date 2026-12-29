import 'dart:ui' show SystemColor;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_4/preferencje.dart';
import 'package:jezyki_i_motywy/m2_1/anatomia.dart';
import 'package:jezyki_i_motywy/m2_4/aplikacja_akcentu.dart';
import 'package:jezyki_i_motywy/m2_4/kontrast.dart';
import 'package:jezyki_i_motywy/m2_4/paleta.dart';
import 'package:jezyki_i_motywy/m2_4/wybrany_akcent.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:jezyki_i_motywy/wspolne/tokeny.dart';
import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

import 'pomocnicze.dart';

Hct hct(Color kolor) => Hct.fromInt(kolor.toARGB32());

ColorScheme paleta(
  Color zrodlo, {
  Brightness jasnosc = Brightness.light,
  DynamicSchemeVariant wariant = DynamicSchemeVariant.tonalSpot,
  double kontrast = 0,
}) => ColorScheme.fromSeed(
  seedColor: zrodlo,
  brightness: jasnosc,
  dynamicSchemeVariant: wariant,
  contrastLevel: kontrast,
);

void main() {
  test('tonalSpot bierze z koloru źródłowego tylko odcień', () {
    final szary = paletaAkcentow['szary']!;
    expect(hct(szary).chroma, lessThan(2));
    expect(hct(szary).hue.round(), 209);
    // Szary daje morską paletę, bo odcień szarości to 209°.
    expect(szesnastkowo(paleta(szary).primary), '#006874');
    expect(
      szesnastkowo(
        paleta(szary, wariant: DynamicSchemeVariant.vibrant).primary,
      ),
      '#006874',
    );
    // Wierny bierze też nasycenie: szarość zostaje szarością.
    expect(
      szesnastkowo(
        paleta(szary, wariant: DynamicSchemeVariant.fidelity).primary,
      ),
      '#5C5C5D',
    );
    expect(bezBarwy(szary), isTrue);
    expect(
      [
        for (final MapEntry(:key, :value) in paletaAkcentow.entries)
          if (bezBarwy(value)) key,
      ],
      ['szary'],
    );
  });

  test('paleta akcentów: żadna kombinacja nie ma słabego kontrastu', () {
    for (final kolor in paletaAkcentow.values) {
      for (final wariant in wariantyAkcentu) {
        for (final poziom in poziomyKontrastu) {
          for (final jasnosc in Brightness.values) {
            final s = paleta(
              kolor,
              jasnosc: jasnosc,
              wariant: wariant,
              kontrast: poziom,
            );
            expect(slabeKontrasty(s), isEmpty);
          }
        }
      }
    }
  });

  test('#33FFDD w wariancie fidelity: 4,47 w ciemnym, 0,5 naprawia', () {
    final mieta = kolorZTekstu('#33FFDD')!;
    ColorScheme ciemna(double poziom) => paleta(
      mieta,
      jasnosc: Brightness.dark,
      wariant: DynamicSchemeVariant.fidelity,
      kontrast: poziom,
    );
    final slabe = slabeKontrasty(ciemna(0));
    expect(slabe, hasLength(1));
    expect(slabe.single.$1.nazwa, 'onPrimaryContainer / primaryContainer');
    expect(slabe.single.$2, closeTo(4.47, 0.005));
    // primaryContainer to prawie dokładnie kolor źródłowy.
    expect(szesnastkowo(ciemna(0).primaryContainer), '#30FDDC');
    expect(slabeKontrasty(ciemna(0.5)), isEmpty);
    // Ten sam kolor w wariancie tonalSpot i w jasnym motywie: bez uwag.
    expect(slabeKontrasty(paleta(mieta, jasnosc: Brightness.dark)), isEmpty);
    expect(
      slabeKontrasty(paleta(mieta, wariant: DynamicSchemeVariant.fidelity)),
      isEmpty,
    );
  });

  test('statusy idą za poziomem kontrastu palety', () {
    final zwykle = KoloryStatusow.zharmonizowane(
      zrodlo: kolorZrodlowy,
      jasnosc: Brightness.light,
    );
    final wysokie = KoloryStatusow.zharmonizowane(
      zrodlo: kolorZrodlowy,
      jasnosc: Brightness.light,
      kontrast: 1,
    );
    expect(
      kontrast(wysokie.sukces.kolor, wysokie.sukces.naKolorze),
      greaterThan(kontrast(zwykle.sukces.kolor, zwykle.sukces.naKolorze)),
    );
    expect(
      motyw(Brightness.light, kontrast: 1).extension<KoloryStatusow>(),
      wysokie,
    );
    // Bez parametrów nazwanych motyw() jest taki jak w module 2.2.
    expect(
      motyw(Brightness.light).colorScheme,
      ColorScheme.fromSeed(seedColor: kolorZrodlowy),
    );
  });

  test('SystemColor: poza webem niedostępny, useSystemColors bez skutku', () {
    expect(SystemColor.platformProvidesSystemColors, isFalse);
    expect(
      () => SystemColor.light.accentColor,
      throwsA(isA<UnsupportedError>()),
    );
    expect(
      ThemeData(useSystemColors: true).colorScheme,
      ThemeData().colorScheme,
    );
  });

  test('motywyAkcentu: liczone raz na zmianę ustawień', () async {
    final kontener = ProviderContainer(
      overrides: [
        preferencjeProvider.overrideWithValue(await preferencjeTestowe()),
      ],
    );
    addTearDown(kontener.dispose);
    final sub = kontener.listen(motywyAkcentuProvider, (_, _) {});
    addTearDown(sub.close);
    final pierwsze = kontener.read(motywyAkcentuProvider);
    expect(identical(kontener.read(motywyAkcentuProvider), pierwsze), isTrue);
    await kontener
        .read(wybranyAkcentProvider.notifier)
        .ustawKolor(paletaAkcentow['zielony']);
    final drugie = kontener.read(motywyAkcentuProvider);
    expect(identical(drugie, pierwsze), isFalse);
    expect(drugie.jasny.colorScheme, paleta(paletaAkcentow['zielony']!));
  });

  test('kolorZTekstu: tylko #RRGGBB', () {
    expect(kolorZTekstu('#3F6FB5'), kolorZrodlowy);
    expect(kolorZTekstu('#3f6fb5'), kolorZrodlowy);
    expect(kolorZTekstu('3F6FB5'), isNull);
    expect(kolorZTekstu('#3F6FB'), isNull);
    expect(kolorZTekstu('#GGGGGG'), isNull);
    expect(kolorZTekstu('zielony'), isNull);
  });
}
