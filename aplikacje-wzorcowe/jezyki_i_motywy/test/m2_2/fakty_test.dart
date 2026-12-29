import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_1/anatomia.dart';
import 'package:jezyki_i_motywy/m2_1/motyw_ze_schematu.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:jezyki_i_motywy/wspolne/tokeny.dart';
import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

import '../m2_1/fakty_test.dart' show kontrast;
import '../m2_1/pomocnicze.dart';

double odcien(Color kolor) => Hct.fromInt(kolor.toARGB32()).hue;

String opis(KolorStatusu k) => [
  k.kolor,
  k.naKolorze,
  k.kontener,
  k.naKontenerze,
].map(szesnastkowo).join(' ');

void main() {
  test('harmonizacja: odcień w stronę źródła, najwyżej o 15°', () {
    expect(odcien(kolorZrodlowy).round(), 262);
    String przesuniecie(Color baza) {
      final przed = odcien(baza);
      final po = odcien(zharmonizuj(baza, kolorZrodlowy));
      return '${przed.round()} → ${po.round()}';
    }

    expect(przesuniecie(bazaSukcesu), '146 → 160');
    expect(przesuniecie(bazaOstrzezenia), '79 → 64');
    expect(przesuniecie(bazaInformacji), '250 → 256');
    // Ton zostaje, nasycenie spada, gdy nowego odcienia nie da się
    // wyświetlić z dawnym nasyceniem.
    final amber = Hct.fromInt(bazaOstrzezenia.toARGB32());
    final poHarmonizacji = Hct.fromInt(
      zharmonizuj(bazaOstrzezenia, kolorZrodlowy).toARGB32(),
    );
    expect(poHarmonizacji.tone, closeTo(amber.tone, 0.1));
    expect(amber.chroma - poHarmonizacji.chroma, closeTo(17, 0.5));
    // Pomarańcz krótszą drogą do 262° idzie przez 0°, czyli w stronę czerwieni.
    expect(przesuniecie(const Color(0xFFE65100)), '39 → 24');
    expect(
      szesnastkowo(zharmonizuj(const Color(0xFFE65100), kolorZrodlowy)),
      '#EB4842',
    );
  });

  test('statusy jasne i ciemne: role i kontrast', () {
    final jasne = KoloryStatusow.zharmonizowane(
      zrodlo: kolorZrodlowy,
      jasnosc: Brightness.light,
    );
    final ciemne = KoloryStatusow.zharmonizowane(
      zrodlo: kolorZrodlowy,
      jasnosc: Brightness.dark,
    );
    expect(opis(jasne.sukces), '#286A48 #FFFFFF #ADF2C6 #075232');
    expect(opis(ciemne.sukces), '#92D5AB #003920 #075232 #ADF2C6');
    expect(opis(jasne.ostrzezenie), '#865318 #FFFFFF #FFDCBE #693C00');
    expect(opis(ciemne.ostrzezenie), '#FDB975 #4A2800 #693C00 #FFDCBE');
    expect(opis(jasne.informacja), '#38608F #FFFFFF #D2E4FF #1D4875');
    for (final k in [
      jasne.sukces,
      jasne.ostrzezenie,
      jasne.informacja,
      ciemne.sukces,
      ciemne.ostrzezenie,
      ciemne.informacja,
    ]) {
      expect(kontrast(k.kolor, k.naKolorze), greaterThan(6.4));
      expect(kontrast(k.kontener, k.naKontenerze), greaterThan(7));
    }
  });

  test('extension<T>() bez rozszerzenia w motywie: null', () {
    expect(motyw(Brightness.light).extension<KoloryStatusow>(), isNotNull);
    expect(ThemeData().extension<KoloryStatusow>(), isNull);
    expect(
      motywZeSchematu(motyw(Brightness.light).colorScheme).extensions,
      isEmpty,
    );
  });

  testWidgets('copyWith zachowuje rozszerzenia, nowy ThemeData nie', (
    tester,
  ) async {
    final kontekst = await zbuduj(
      tester,
      motyw(Brightness.light),
      const SizedBox(),
    );
    final bazowy = Theme.of(kontekst);
    expect(
      bazowy.copyWith(cardTheme: const CardThemeData()).extensions,
      bazowy.extensions,
    );
    final nowy = ThemeData(colorScheme: bazowy.colorScheme);
    expect(nowy.extensions, isEmpty);
  });

  testWidgets('context.statusy bez rozszerzenia: wyjątek', (tester) async {
    await zbuduj(
      tester,
      motyw(Brightness.light),
      Theme(
        data: motywZeSchematu(motyw(Brightness.light).colorScheme),
        child: Builder(
          builder: (context) => ColoredBox(color: context.statusy.sukces.kolor),
        ),
      ),
    );
    expect(
      '${tester.takeException()}',
      'Null check operator used on a null value',
    );
  });

  test('lerp rozszerzeń: kolory i wymiary w połowie drogi', () {
    final jasny = motyw(Brightness.light);
    final ciemny = motyw(Brightness.dark);
    final a = jasny.extension<KoloryStatusow>()!;
    final b = ciemny.extension<KoloryStatusow>()!;
    final polowa = ThemeData.lerp(jasny, ciemny, 0.5);
    expect(
      polowa.extension<KoloryStatusow>()!.sukces.kolor,
      Color.lerp(a.sukces.kolor, b.sukces.kolor, 0.5),
    );
    const zwarte = Wymiary(
      odstepMaly: 2,
      odstepSredni: 4,
      odstepDuzy: 8,
      promienMaly: 4,
      promienDuzy: 8,
    );
    expect(Wymiary.standardowe.lerp(zwarte, 0.5).odstepDuzy, 12);
    expect(Wymiary.standardowe.lerp(null, 0.5), Wymiary.standardowe);
  });

  test('motyw z tokenami: dwa wywołania dają równe motywy', () {
    expect(motyw(Brightness.light), motyw(Brightness.light));
  });
}
