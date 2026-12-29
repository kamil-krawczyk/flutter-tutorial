import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/m3_1/cwiczenie_ikony.dart';
import 'package:strona/wspolne/aplikacja.dart';

void main() {
  test('ikonaKategorii zwraca stałe z Icons', () {
    expect(ikonaKategorii('zupa'), Icons.soup_kitchen);
    expect(ikonaKategorii('deser'), Icons.cake);
    expect(ikonaKategorii(null), Icons.restaurant);
  });

  testWidgets('każdy przepis ma ikonę swojej kategorii', (tester) async {
    await tester.pumpWidget(const AplikacjaPrzykladu(ekran: EkranKategorii()));
    expect(find.byIcon(Icons.soup_kitchen), findsOneWidget);
    expect(find.byIcon(Icons.restaurant), findsNWidgets(2));
  });
}
