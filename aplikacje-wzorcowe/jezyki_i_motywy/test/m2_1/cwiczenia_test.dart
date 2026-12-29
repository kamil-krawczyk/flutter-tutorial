import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_1/cwiczenie_niszczacy.dart';
import 'package:jezyki_i_motywy/m2_1/motyw_ze_schematu.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:material_ui/material_ui.dart';

import 'pomocnicze.dart';

void main() {
  final schemat = ColorScheme.fromSeed(seedColor: kolorZrodlowy);

  testWidgets('ćwiczenie 1: bez motywów komponentów kształt domyślny', (
    tester,
  ) async {
    OutlinedBorder ksztalt(ThemeData motyw) =>
        motyw.filledButtonTheme.style?.shape?.resolve({}) ??
        const StadiumBorder();
    expect(ksztalt(ThemeData(colorScheme: schemat)), isA<StadiumBorder>());
    expect(
      ksztalt(motywZeSchematu(schemat)),
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
    expect(ThemeData(colorScheme: schemat).cardTheme.color, isNull);
  });

  testWidgets('ćwiczenie 3: styl niszczący', (tester) async {
    await zbuduj(
      tester,
      ThemeData(colorScheme: schemat),
      Column(
        children: [
          FilledButton(
            onPressed: () {},
            style: stylNiszczacy(schemat),
            child: const Text('Usuń'),
          ),
          FilledButton(
            onPressed: null,
            style: stylNiszczacy(schemat),
            child: const Text('Usuń'),
          ),
        ],
      ),
    );
    expect(
      tloPrzycisku(tester, find.byType(FilledButton).at(0)),
      schemat.error,
    );
    expect(
      tloPrzycisku(tester, find.byType(FilledButton).at(1)),
      schemat.onSurface.withAlpha(31),
    );
  });
}
