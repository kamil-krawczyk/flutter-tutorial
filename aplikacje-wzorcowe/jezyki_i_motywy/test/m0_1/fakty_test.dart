import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Locale: zapis z podkreśleniem i znacznik BCP 47', () {
    const plPl = Locale('pl', 'PL');
    expect(plPl.toString(), 'pl_PL');
    expect(plPl.toLanguageTag(), 'pl-PL');
    expect(plPl == const Locale('pl'), isFalse);
  });

  test('Locale.fromSubtags: język, skrypt, region', () {
    const tajwan = Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hant',
      countryCode: 'TW',
    );
    expect(tajwan.toString(), 'zh_Hant_TW');
    expect(tajwan.toLanguageTag(), 'zh-Hant-TW');
    expect(tajwan.scriptCode, 'Hant');
  });

  test('przestarzałe kody są zamieniane na aktualne', () {
    expect(const Locale('iw').languageCode, 'he');
    expect(const Locale('pl', 'BU').countryCode, 'MM');
  });
}
