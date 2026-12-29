import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/l10n/app_localizations.dart';

import '../../tool/generator_pseudo.dart';
import '../../tool/spojnosc_arb.dart' show PlikArb, sprawdzSpojnosc;
import '../golden/pomocnicze.dart';
import '../pomocnicze.dart';

PlikArb plik(String nazwa) =>
    PlikArb.zTekstu(nazwa, File('lib/l10n/$nazwa').readAsStringSync());

void main() {
  test('pliki ARB są spójne', () {
    final szablon = plik('app_pl.arb');
    expect(
      sprawdzSpojnosc(szablon, [plik('app_en.arb'), plik('app_ar.arb')]),
      isEmpty,
    );
  });

  test('pseudolokalizacja jest aktualna', () {
    final zrodlo = File('lib/l10n/app_localizations.dart').readAsStringSync();
    expect(
      File('lib/wspolne/pseudo_lokalizacje.dart').readAsStringSync(),
      generujPseudo(zrodlo),
      reason: 'uruchom: dart run tool/generuj_pseudo.dart',
    );
  });

  test('arabska liczba mnoga: sześć form', () {
    final ar = lookupAppLocalizations(const Locale('ar'));
    expect(ar.zadaniaOczekujace(0), 'كل التغييرات على الخادم');
    expect(ar.zadaniaOczekujace(1), 'تغيير واحد بانتظار الإرسال');
    expect(ar.zadaniaOczekujace(2), 'تغييران بانتظار الإرسال');
    expect(ar.zadaniaOczekujace(3), '3 تغييرات بانتظار الإرسال');
    expect(ar.zadaniaOczekujace(11), '11 تغييرًا بانتظار الإرسال');
    expect(ar.zadaniaOczekujace(100), '100 تغيير بانتظار الإرسال');
  });

  test('język zapasowy: angielski, nie pierwszy alfabetycznie arabski', () {
    const niemiecki = [Locale('de')];
    expect(AppLocalizations.supportedLocales.first, const Locale('en'));
    expect(
      basicLocaleListResolution(niemiecki, AppLocalizations.supportedLocales),
      const Locale('en'),
    );
    // Bez preferred-supported-locales gen-l10n sortuje alfabetycznie.
    expect(
      basicLocaleListResolution(niemiecki, const [
        Locale('ar'),
        Locale('en'),
        Locale('pl'),
      ]),
      const Locale('ar'),
    );
  });

  testWidgets('arabski: od prawej do lewej, adres e-mail w izolacji', (
    tester,
  ) async {
    await pokaz(
      tester,
      adres: '/projekty',
      rozmiar: const Size(800, 600),
      jezyk: 'ar',
    );
    final zalogowano = find.text(
      'تم تسجيل الدخول باسم \u2068ala@example.com\u2069',
    );
    expect(zalogowano, findsOneWidget);
    expect(Directionality.of(tester.element(zalogowano)), TextDirection.rtl);
    // Tytuł paska po prawej stronie okna.
    expect(
      tester.getTopRight(find.text('المشاريع')).dx,
      greaterThan(tester.getTopLeft(find.byTooltip('تحديث')).dx),
    );
    await rozbierz(tester);
  });
}
