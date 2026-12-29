import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

// Ten plik celowo NIE woła initializeDateFormatting z intl: dane dat
// wczytuje aplikacja (delegat material_ui), tak jak w prawdziwym programie.
void main() {
  testWidgets('aplikacja po arabsku: daty cyframi arabskimi, liczby nie', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('ar')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(
      const AplikacjaPrzykladu(ekran: Scaffold(body: Text('x'))),
    );
    final material = MaterialLocalizations.of(tester.element(find.text('x')));
    final data = DateTime(2026, 12, 24);

    expect(material.formatCompactDate(data), '٢٤\u200f/١٢\u200f/٢٠٢٦');
    expect(material.formatFullDate(data), 'الخميس، ٢٤ ديسمبر ٢٠٢٦');
    expect(DateFormat.yMMMMd('ar').format(data), '٢٤ ديسمبر ٢٠٢٦');
    expect(NumberFormat.decimalPattern('ar').format(1234.5), '1,234.5');
    // Cyfry łacińskie w dacie: useNativeDigits = false.
    expect(
      (DateFormat.yMMMMd('ar')..useNativeDigits = false).format(data),
      '24 ديسمبر 2026',
    );
    // Cyfry arabskie w liczbie: wariant z takimi danymi w intl (ar_EG).
    expect(NumberFormat.decimalPattern('ar_EG').format(1234.5), '١٬٢٣٤٫٥');
  });
}
