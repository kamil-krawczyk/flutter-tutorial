import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strona/m2_1/lista_zakupow.dart';
import 'package:strona/m2_1/przegladarka.dart';
import 'package:strona/wspolne/aplikacja.dart';

/// Atrapa API przeglądarki: zapisuje wywołania, a na życzenie rzuca błąd.
class AtrapaPrzegladarki implements Przegladarka {
  AtrapaPrzegladarki({this.umieUdostepniac = true, this.blad});

  @override
  final bool umieUdostepniac;

  /// Błąd, który rzucają kopiujListe i udostepnij.
  final BladPrzegladarki? blad;

  final skopiowane = <ListaZakupow>[];
  final udostepnione = <Uri>[];
  final motyw = StreamController<bool>();

  @override
  Future<void> kopiujListe(ListaZakupow lista) async {
    if (blad case final blad?) throw blad;
    skopiowane.add(lista);
  }

  @override
  Future<void> udostepnij({required String tytul, required Uri adres}) async {
    if (blad case final blad?) throw blad;
    udostepnione.add(adres);
  }

  @override
  void drukuj(ListaZakupow lista) {}

  @override
  bool get ciemnyMotyw => false;

  @override
  Stream<bool> get zmianyMotywu => motyw.stream;
}

Future<void> uruchom(WidgetTester tester, Przegladarka przegladarka) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [przegladarkaProvider.overrideWithValue(przegladarka)],
      child: const AplikacjaPrzykladu(ekran: EkranListyZakupow()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('kopiowanie listy i komunikat', (tester) async {
    final atrapa = AtrapaPrzegladarki();
    await uruchom(tester, atrapa);
    await tester.tap(find.byTooltip('Copy list'));
    await tester.pump();
    expect(atrapa.skopiowane.single.pozycje, contains('1 kg dyni'));
    expect(find.text('The shopping list is on the clipboard'), findsOneWidget);
  });

  testWidgets('NotAllowedError: komunikat o braku zgody', (tester) async {
    await uruchom(
      tester,
      AtrapaPrzegladarki(
        blad: const BladPrzegladarki(
          'NotAllowedError',
          'Document is not focused.',
        ),
      ),
    );
    await tester.tap(find.byTooltip('Copy list'));
    await tester.pump();
    expect(
      find.text('The browser did not allow access to the clipboard'),
      findsOneWidget,
    );
  });

  testWidgets('bez navigator.share link trafia do schowka', (tester) async {
    String? schowek;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (wywolanie) async {
        if (wywolanie.method == 'Clipboard.setData') {
          schowek = (wywolanie.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final atrapa = AtrapaPrzegladarki(umieUdostepniac: false);
    await uruchom(tester, atrapa);
    await tester.tap(find.byTooltip('Share link'));
    await tester.pump();
    expect(atrapa.udostepnione, isEmpty);
    expect(schowek, Uri.base.toString());
    expect(find.text('Link copied to the clipboard'), findsOneWidget);
  });

  testWidgets('zamknięte okno udostępniania (AbortError) to nie błąd', (
    tester,
  ) async {
    await uruchom(
      tester,
      AtrapaPrzegladarki(
        blad: const BladPrzegladarki('AbortError', 'Share canceled'),
      ),
    );
    await tester.tap(find.byTooltip('Share link'));
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('zmiana motywu przeglądarki przychodzi strumieniem', (
    tester,
  ) async {
    final atrapa = AtrapaPrzegladarki();
    await uruchom(tester, atrapa);
    expect(find.text('Browser theme: matchMedia says light'), findsOneWidget);
    atrapa.motyw.add(true);
    await tester.pumpAndSettle();
    expect(find.text('Browser theme: matchMedia says dark'), findsOneWidget);
  });
}
