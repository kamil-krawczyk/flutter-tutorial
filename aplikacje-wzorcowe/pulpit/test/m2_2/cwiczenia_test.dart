import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m2_2/cwiczenie_nowsza.dart';
import 'package:pulpit/m2_2/cwiczenie_usun.dart';
import 'package:pulpit/m2_2/sesja.dart';
import 'package:pulpit/wspolne/aplikacja.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('ćwiczenie 1: sesja z nowszej wersji daje komunikat', (
    tester,
  ) async {
    await tester.pumpWidget(
      const AplikacjaPrzykladu(
        ekran: OstrzezenieSesji(odczyt: NowszaWersja(3), child: Scaffold()),
      ),
    );
    await tester.pump();
    expect(
      find.text(
        'The session was saved by a newer version of the app (format 3). '
        'This version will not change it.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('ćwiczenie 1: zwykła sesja bez komunikatu', (tester) async {
    await tester.pumpWidget(
      const AplikacjaPrzykladu(
        ekran: OstrzezenieSesji(odczyt: BrakSesji(), child: Scaffold()),
      ),
    );
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
  });

  test(
    'ćwiczenie 3: usunDaneAplikacji czyści katalogi i preferencje',
    () async {
      final dane = Directory.systemTemp.createTempSync('dane');
      addTearDown(() => dane.deleteSync(recursive: true));
      File('${dane.path}/sesja.json').writeAsStringSync('{}');
      Directory('${dane.path}/kopie').createSync();
      final preferencje = await SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(
          allowList: {'okno.geometria'},
        ),
      );
      await preferencje.setString('okno.geometria', '{}');

      await usunDaneAplikacji([
        dane,
        Directory('${dane.path}-nie-ma'),
      ], preferencje);

      expect(dane.listSync(), isEmpty);
      expect(preferencje.keys, isEmpty);
    },
  );
}
