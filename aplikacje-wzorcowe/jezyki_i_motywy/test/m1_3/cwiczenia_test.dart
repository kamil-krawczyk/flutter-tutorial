import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:jezyki_i_motywy/m1_3/cwiczenie_tlumaczenia_z_regionem.dart';
import 'package:jezyki_i_motywy/wspolne/aplikacja.dart';
import 'package:jezyki_i_motywy/wspolne/wybor_jezyka.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final chwila = DateTime(2026, 12, 24, 15, 30);

  testWidgets('ćwiczenie 1: ARB po amerykańsku, kod po brytyjsku', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = [const Locale('en', 'GB')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    late String zArb, zKodu;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        localeListResolutionCallback: wybierzJezyk,
        home: Builder(
          builder: (context) {
            final jezyk = Localizations.localeOf(context).toString();
            zArb = context.l10n.arbOstatniaZmiana(chwila);
            zKodu = DateFormat.yMMMd(jezyk).add_jm().format(chwila);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(zArb, 'Last change: Dec 24, 2026 3:30 PM');
    expect(zKodu, '24 Dec 2026 15:30');
  });

  test('ćwiczenie 2: Z na końcu daje DateTime w UTC', () {
    final spotkanie = DateTime.parse('2026-12-24T14:30:00Z');
    expect(spotkanie.isUtc, isTrue);
    expect(DateFormat.Hm('pl').format(spotkanie), '14:30');
    final lokalnie = spotkanie.toLocal();
    expect(lokalnie.isUtc, isFalse);
    expect(lokalnie.isAtSameMomentAs(spotkanie), isTrue);
  });

  test('ćwiczenie 3: tłumaczenia z regionem', () {
    final gb = tlumaczeniaZRegionem(const Locale('en', 'GB'));
    expect(gb.localeName, 'en_GB');
    expect(gb.arbDodalZadania('Ala', 'zenski', 1), 'Ala added a task');
    expect(gb.arbBudzet(1250000), 'Project budget: zł1.25m');
    final pl = tlumaczeniaZRegionem(const Locale('pl', 'PL'));
    expect(pl.localeName, 'pl_PL');
    expect(pl.arbCzasPracy(1.5), 'Zarejestrowano 1,5 godziny pracy');
  });

  testWidgets('ćwiczenie 3: delegat w MaterialApp', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('en', 'GB')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    late String zArb;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: delegatyZRegionem,
        supportedLocales: AppLocalizations.supportedLocales,
        localeListResolutionCallback: wybierzJezyk,
        home: Builder(
          builder: (context) {
            zArb = context.l10n.arbOstatniaZmiana(chwila);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(zArb, 'Last change: 24 Dec 2026 15:30');
  });
}
