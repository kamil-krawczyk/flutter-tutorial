import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jezyki_i_motywy/m1_3/formaty.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

/// Uruchamia ekran formatów z listą języków [jezyki].
Future<void> uruchom(WidgetTester tester, List<Locale> jezyki) async {
  tester.platformDispatcher.localesTestValue = jezyki;
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  // Wysokie okno: cała lista bez przewijania.
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranFormatow())),
  );
}

/// Wartość z wiersza o podanej etykiecie.
String wartosc(WidgetTester tester, String etykieta) {
  final wiersz = tester.widget<ListTile>(
    find.ancestor(of: find.text(etykieta), matching: find.byType(ListTile)),
  );
  return (wiersz.title! as Text).data!;
}

void main() {
  testWidgets('pl_PL: polskie formaty i sortowanie', (tester) async {
    await uruchom(tester, [const Locale('pl', 'PL')]);
    expect(
      wartosc(tester, 'Data pełna (yMMMMEEEEd)'),
      'czwartek, 24 grudnia 2026',
    );
    expect(wartosc(tester, 'Miesiąc (yMMMM, wielka litera)'), 'Grudzień 2026');
    expect(wartosc(tester, 'Godzina (TimeOfDay.format)'), '15:30');
    expect(wartosc(tester, '21 gru 2026 09:15'), '3 dni temu');
    expect(wartosc(tester, 'Budżet w złotych (currency)'), '1 234,50 PLN');
    expect(
      wartosc(tester, 'Sortowanie po polsku'),
      'Anna, Lena, Łucja, Szymon, Ścibor, Zenon, Żaneta',
    );
    expect(wartosc(tester, 'Godzina z serwera w UTC, bez toLocal()'), '14:30');
    expect(
      wartosc(tester, 'Godzina z serwera po toLocal()'),
      DateFormat.Hm('pl').format(zSerwera.toLocal()),
    );
  });

  testWidgets('en_US i en_GB: ten sam tekst, inne formaty', (tester) async {
    await uruchom(tester, [const Locale('en', 'US')]);
    expect(wartosc(tester, 'Short date (yMd)'), '12/24/2026');
    expect(wartosc(tester, 'Time (DateFormat.jm)'), '3:30 PM');
    // Material oddziela PM zwykłą spacją, intl wąską twardą (U+202F).
    expect(wartosc(tester, 'Time (TimeOfDay.format)'), '3:30 PM');

    await uruchom(tester, [const Locale('en', 'GB')]);
    expect(wartosc(tester, 'Short date (yMd)'), '24/12/2026');
    expect(wartosc(tester, 'Time (DateFormat.jm)'), '15:30');
    expect(
      wartosc(tester, 'Budget, compact (compactSimpleCurrency)'),
      'zł1.25m',
    );
  });

  testWidgets('alwaysUse24HourFormat zmienia TimeOfDay.format, nie intl', (
    tester,
  ) async {
    tester.platformDispatcher.alwaysUse24HourFormatTestValue = true;
    addTearDown(tester.platformDispatcher.clearAlwaysUse24HourTestValue);
    await uruchom(tester, [const Locale('en', 'US')]);
    expect(wartosc(tester, 'Time (TimeOfDay.format)'), '15:30');
    expect(wartosc(tester, 'Time (DateFormat.jm)'), '3:30 PM');
  });

  testWidgets('MaterialApp nie ustawia Intl.defaultLocale', (tester) async {
    await uruchom(tester, [const Locale('pl', 'PL')]);
    expect(Intl.defaultLocale, isNull);
  });
}
