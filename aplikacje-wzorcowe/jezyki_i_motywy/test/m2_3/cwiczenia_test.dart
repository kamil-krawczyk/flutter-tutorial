import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_2/statusy.dart';
import 'package:jezyki_i_motywy/m2_3/aplikacja_motywu.dart';
import 'package:jezyki_i_motywy/m2_3/cwiczenie_podglad.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:jezyki_i_motywy/wspolne/tokeny.dart';
import 'package:material_ui/material_ui.dart';

import '../m2_1/pomocnicze.dart';
import 'fakty_test.dart' show Korzen, korzen;

/// Rozszerzenie, którego lerp przełącza wartość w połowie.
class Polowkowe extends ThemeExtension<Polowkowe> {
  const Polowkowe(this.kolor);

  final Color kolor;

  @override
  Polowkowe copyWith({Color? kolor}) => Polowkowe(kolor ?? this.kolor);

  @override
  Polowkowe lerp(Polowkowe? other, double t) =>
      t < 0.5 ? this : (other ?? this);
}

void main() {
  final jasny = motyw(Brightness.light);
  final ciemny = motyw(Brightness.dark);

  Color tloZnacznika(WidgetTester tester) {
    final znacznik = tester.widget<Container>(
      find.ancestor(of: find.text('Done'), matching: find.byType(Container)),
    );
    return (znacznik.decoration! as BoxDecoration).color!;
  }

  testWidgets('ćwiczenie 1: lerp z t < 0.5 przeskakuje w połowie', (
    tester,
  ) async {
    const bialy = Polowkowe(Color(0xFFFFFFFF));
    const czarny = Polowkowe(Color(0xFF000000));
    await tester.pumpWidget(
      Korzen(
        motywy: () => (
          jasny.copyWith(extensions: [bialy]),
          ciemny.copyWith(extensions: [czarny]),
        ),
        dziecko: const SizedBox(),
      ),
    );
    Polowkowe token() =>
        Theme.of(tester.element(find.byType(SizedBox))).extension()!;
    korzen(tester).ustaw(ThemeMode.dark);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 99));
    expect(token(), bialy);
    await tester.pump(const Duration(milliseconds: 1));
    expect(token(), czarny);
  });

  testWidgets('ćwiczenie 2: tokeny tylko w jasnym motywie', (tester) async {
    await tester.pumpWidget(
      Korzen(
        motywy: () => (jasny, ThemeData(colorScheme: ciemny.colorScheme)),
        dziecko: Scaffold(body: KartaProjektu(projektyPrzykladowe.first)),
      ),
    );
    final jasneStatusy = jasny.extension<KoloryStatusow>()!;
    korzen(tester).ustaw(ThemeMode.dark);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    // Ciemna paleta prawie gotowa, a statusy nadal jasne.
    expect(tloZnacznika(tester), jasneStatusy.sukces.kontener);
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      '${tester.takeException()}',
      'Null check operator used on a null value',
    );
  });

  testWidgets('ćwiczenie 3: lokalny AnimatedTheme', (tester) async {
    await zbuduj(
      tester,
      jasny,
      const PodgladKarty(),
      jezyk: const Locale('en'),
    );
    final jasneStatusy = jasny.extension<KoloryStatusow>()!;
    final ciemneStatusy = ciemny.extension<KoloryStatusow>()!;
    expect(tloZnacznika(tester), jasneStatusy.sukces.kontener);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump(czasPrzejscia ~/ 2);
    expect(
      tloZnacznika(tester),
      Color.lerp(
        jasneStatusy.sukces.kontener,
        ciemneStatusy.sukces.kontener,
        0.5,
      ),
    );
    await tester.pump(czasPrzejscia ~/ 2);
    expect(tloZnacznika(tester), ciemneStatusy.sukces.kontener);
    // Motyw aplikacji się nie zmienił.
    expect(
      Theme.of(tester.element(find.byType(SwitchListTile))).brightness,
      Brightness.light,
    );
  });
}
