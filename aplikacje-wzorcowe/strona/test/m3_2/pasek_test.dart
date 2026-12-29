import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/l10n/app_localizations.dart';
import 'package:strona/m3_2/pasek_sieci.dart';

void main() {
  testWidgets('pasek jest widoczny tylko bez sieci', (tester) async {
    final siec = StreamController<bool>();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('pl'),
        home: PasekSieci(siec: siec.stream, child: const Text('przepisy')),
      ),
    );
    await tester.pumpAndSettle(); // tłumaczenia ładują się asynchronicznie
    final pasek = find.text(
      'Brak sieci. Widzisz wersję zapisaną w przeglądarce.',
    );

    siec.add(true);
    await tester.pumpAndSettle();
    expect(pasek, findsNothing);

    siec.add(false);
    await tester.pumpAndSettle();
    expect(pasek, findsOneWidget);
    expect(find.text('przepisy'), findsOneWidget);

    siec.add(true);
    await tester.pumpAndSettle();
    expect(pasek, findsNothing);
    await siec.close();
  });
}
