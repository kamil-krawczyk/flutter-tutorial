@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter_test/flutter_test.dart';
import 'package:strona/m2_2/osadzanie.dart';
import 'package:web/web.dart' as web;

void main() {
  testWidgets('zdarzenia między stroną a widokiem', (tester) async {
    final host =
        ui_web.views.getHostElement(tester.view.viewId)! as web.HTMLElement;
    final odebrane = <int>[];
    final sluchacz = ((web.CustomEvent zdarzenie) {
      odebrane.add((zdarzenie.detail! as JSNumber).toDartInt);
    }).toJS;
    host.addEventListener('porcje', sluchacz);
    addTearDown(() => host.removeEventListener('porcje', sluchacz));

    await tester.pumpWidget(KalkulatorNaStronie(viewId: tester.view.viewId));
    await tester.pumpAndSettle();
    // Bez initialData i bez data-porcje: 4.
    expect(find.text('4 servings'), findsOneWidget);

    // Flutter → strona.
    await tester.tap(find.byTooltip('More servings'));
    await tester.pump();
    expect(odebrane, [5]);

    // Strona → Flutter (widok odsyła nową liczbę z powrotem).
    host.dispatchEvent(
      web.CustomEvent('ustaw-porcje', web.CustomEventInit(detail: 2.toJS)),
    );
    await tester.pump();
    expect(find.text('2 servings'), findsOneWidget);
    expect(odebrane, [5, 2]);
  });
}
