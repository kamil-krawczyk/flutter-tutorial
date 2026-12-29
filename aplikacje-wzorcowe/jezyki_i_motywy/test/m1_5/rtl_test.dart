import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m1_5/rtl.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:material_ui/material_ui.dart';

/// Uruchamia ekran tak, jakby system podał listę [jezyki].
Future<void> uruchom(WidgetTester tester, List<Locale> jezyki) async {
  tester.platformDispatcher.localesTestValue = jezyki;
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranRtl())),
  );
}

/// Czy ikona [ikona] jest narysowana w lustrzanym odbiciu.
bool odbita(WidgetTester tester, IconData ikona) {
  final transformacje = find.descendant(
    of: find.byIcon(ikona).first,
    matching: find.byType(Transform),
  );
  if (transformacje.evaluate().isEmpty) return false;
  return tester.widget<Transform>(transformacje.first).transform.storage[0] ==
      -1;
}

void main() {
  testWidgets('arabski: kierunek od prawej do lewej', (tester) async {
    await uruchom(tester, [const Locale('ar')]);
    final kontekst = tester.element(find.text('من اليمين إلى اليسار'));
    expect(Directionality.of(kontekst), TextDirection.rtl);

    // Awatar przy prawej krawędzi, strzałka przy lewej.
    final awatar = tester.getCenter(find.byType(CircleAvatar).first);
    final strzalka = tester.getCenter(find.byIcon(Icons.chevron_right).first);
    expect(awatar.dx, greaterThan(700));
    expect(strzalka.dx, lessThan(100));
    expect(odbita(tester, Icons.chevron_right), isTrue);
    expect(odbita(tester, Icons.send), isTrue);
    expect(odbita(tester, Icons.logout), isFalse);
  });

  testWidgets('arabski: sześć form liczby mnogiej', (tester) async {
    await uruchom(tester, [const Locale('ar')]);
    for (final tekst in [
      'لم تُضِف \u2068Ala\u2069 أي مهمة',
      'أضافت \u2068Ala\u2069 مهمة واحدة',
      'أضافت \u2068Ala\u2069 مهمتين',
      'أضافت \u2068Ala\u2069 3 مهام',
      'أضافت \u2068Ala\u2069 11 مهمة',
      'أضافت \u2068Ala\u2069 100 مهمة',
    ]) {
      expect(find.text(tekst), findsOneWidget, reason: tekst);
    }
  });

  testWidgets('EdgeInsets.only(left:) a EdgeInsetsDirectional', (tester) async {
    await uruchom(tester, [const Locale('ar')]);
    final fizyczny = tester.getRect(
      find.text('مسافة من اليسار (EdgeInsets.only)'),
    );
    final logiczny = tester.getRect(
      find.text('مسافة من البداية (EdgeInsetsDirectional)'),
    );
    // Oba teksty przy prawej krawędzi (centerStart), ale odstęp 48
    // tylko w wersji logicznej odsuwa tekst od prawej.
    expect(800 - fizyczny.right, 16 + 8);
    expect(800 - logiczny.right, 16 + 48 + 8);
  });

  testWidgets('polski: ten sam ekran od lewej do prawej', (tester) async {
    await uruchom(tester, [const Locale('pl')]);
    expect(find.text('Od prawej do lewej'), findsOneWidget);
    expect(find.text('Ala dodała 11 zadań'), findsNothing);
    expect(find.text('\u2068Ala\u2069 dodała 11 zadań'), findsOneWidget);
    final awatar = tester.getCenter(find.byType(CircleAvatar).first);
    expect(awatar.dx, lessThan(100));
    expect(odbita(tester, Icons.chevron_right), isFalse);
    final logiczny = tester.getRect(
      find.text('Odstęp od początku (EdgeInsetsDirectional)'),
    );
    expect(logiczny.left, 16 + 48 + 8);
  });
}
