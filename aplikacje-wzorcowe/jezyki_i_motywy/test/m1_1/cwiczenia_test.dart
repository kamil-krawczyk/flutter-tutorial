import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_1/cwiczenie_chinski.dart';
import 'package:jezyki_i_motywy/m1_1/cwiczenie_jezyk_opcji.dart';
import 'package:jezyki_i_motywy/wspolne/wybor_jezyka.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('ćwiczenie 2: jezykZOpcji', () {
    test('sam język, region, skrypt', () {
      expect(jezykZOpcji(''), isNull);
      expect(jezykZOpcji('pl'), const Locale('pl'));
      expect(jezykZOpcji('en_GB'), const Locale('en', 'GB'));
      expect(jezykZOpcji('en-GB'), const Locale('en', 'GB'));
      expect(
        jezykZOpcji('zh_Hant'),
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      );
      expect(
        jezykZOpcji('zh-Hant-TW'),
        const Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hant',
          countryCode: 'TW',
        ),
      );
    });
    test('en_GB z opcji przechodzi przez wybierzJezyk z regionem', () {
      expect(
        wybierzJezyk(
          [jezykZOpcji('en_GB')!],
          const [Locale('en'), Locale('pl')],
        ),
        const Locale('en', 'GB'),
      );
    });
  });

  group('ćwiczenie 3: wybierzZChinskim', () {
    const hant = Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant');
    const aplikacja = [Locale('en'), Locale('zh'), hant];
    test('Tajwan i Hongkong bez skryptu: tradycyjny', () {
      expect(wybierzZChinskim([const Locale('zh', 'TW')], aplikacja), hant);
      expect(wybierzZChinskim([const Locale('zh', 'HK')], aplikacja), hant);
    });
    test('Chiny: uproszczony, inne języki bez zmian', () {
      expect(
        wybierzZChinskim([const Locale('zh', 'CN')], aplikacja),
        const Locale('zh'),
      );
      expect(
        wybierzZChinskim([const Locale('de')], aplikacja),
        const Locale('en'),
      );
    });
  });
}
