import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:jezyki_i_motywy/m1_5/cwiczenie_kierunek.dart';
import 'package:material_ui/material_ui.dart';

/// Ćwiczenie 2: strzałka „odwracana” ręcznie.
class _StrzalkaDalej extends StatelessWidget {
  const _StrzalkaDalej();

  @override
  Widget build(BuildContext context) {
    // ❌ Icons.arrow_forward odwraca się sama: tu odwraca się dwa razy.
    return Transform.flip(
      flipX: Directionality.of(context) == TextDirection.rtl,
      child: const Icon(Icons.arrow_forward),
    );
  }
}

void main() {
  test('ćwiczenie 1: kategorie dla 2, 102, 103 i 1.5', () {
    String forma(num n) => Intl.pluralLogic(
      n,
      locale: 'ar',
      zero: 'zero',
      one: 'one',
      two: 'two',
      few: 'few',
      many: 'many',
      other: 'other',
    );
    expect(
      [forma(2), forma(102), forma(103), forma(1.5)],
      ['two', 'other', 'few', 'other'],
    );
  });

  testWidgets('ćwiczenie 2: dwa odbicia to brak odbicia', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Center(child: _StrzalkaDalej()),
      ),
    );
    final odbicia = tester
        .widgetList<Transform>(find.byType(Transform))
        .where((transformacja) => transformacja.transform.storage[0] == -1);
    expect(odbicia, hasLength(2));
  });

  group('ćwiczenie 3: kierunekWpisu', () {
    test('tekst arabski w polskiej aplikacji: rtl', () {
      expect(
        kierunekWpisu('اجتماع الساعة 10', TextDirection.ltr),
        TextDirection.rtl,
      );
    });
    test('tekst polski w arabskiej aplikacji: ltr', () {
      expect(
        kierunekWpisu('Spotkanie o 10', TextDirection.rtl),
        TextDirection.ltr,
      );
    });
    test('przewaga słów decyduje: dwa arabskie na trzy to rtl', () {
      expect(
        kierunekWpisu('Spotkanie اجتماع الساعة', TextDirection.ltr),
        TextDirection.rtl,
      );
    });
    test('cyfry liczą się jako słabo ltr', () {
      expect(kierunekWpisu('10 20', TextDirection.rtl), TextDirection.ltr);
    });
    test('bez liter i cyfr: kierunek domyślny', () {
      expect(kierunekWpisu('...', TextDirection.rtl), TextDirection.rtl);
      expect(kierunekWpisu('   ', TextDirection.ltr), TextDirection.ltr);
    });
  });
}
