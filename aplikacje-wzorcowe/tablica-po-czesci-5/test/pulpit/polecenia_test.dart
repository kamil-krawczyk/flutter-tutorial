import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tablica/dane/api.dart';
import 'package:tablica/domena/model.dart';
import 'package:tablica/pulpit/polecenia.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/aplikacja.dart';
import 'package:tablica/ui/nawigacja/adres_ekranu.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';
import '../ui/projekt_koncowy_test.dart' show przygotujOkno;

final linuxIMac = TargetPlatformVariant({
  TargetPlatform.linux,
  TargetPlatform.macOS,
});

/// Cmd+[klawisz] na macOS, Ctrl+[klawisz] na Linuksie.
Future<void> wcisnij(WidgetTester tester, LogicalKeyboardKey klawisz) async {
  final modyfikator = defaultTargetPlatform == TargetPlatform.macOS
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(modyfikator);
  await tester.sendKeyEvent(klawisz);
  await tester.sendKeyUpEvent(modyfikator);
  await tester.pumpAndSettle();
}

void main() {
  late AtrapaSerwera serwer;
  late ProviderContainer kontener;

  Future<void> uruchom(WidgetTester tester, {ProjectRole? rola}) async {
    przygotujOkno(tester, 1280, '/projekty/1');
    serwer = AtrapaSerwera(rola: rola ?? ProjectRole.owner)
      ..dodajZadanie('Mleko');
    kontener = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(serwer.obsluz), bazaTestowa()],
    );
    await kontener
        .read(sesjaProvider.notifier)
        .zaloguj('ala@example.com', AtrapaSerwera.haslo);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: kontener,
        child: AplikacjaTablicy(
          rama: (context, child) => MenuTablicy(child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('projekt i zadanie z adresu ekranu', () {
    expect(projektZAdresu(Uri.parse('/projekty/7?zadanie=3')), 7);
    expect(zadanieZAdresu(Uri.parse('/projekty/7?zadanie=3')), 3);
    expect(projektZAdresu(Uri.parse('/projekty/7/czlonkowie')), 7);
    expect(zadanieZAdresu(Uri.parse('/projekty/7')), isNull);
    expect(projektZAdresu(Uri.parse('/projekty')), isNull);
    expect(zadanieZAdresu(Uri.parse('/ustawienia?zadanie=3')), isNull);
  });

  testWidgets('skrót nowego zadania: dialog, zadanie na serwerze', (
    tester,
  ) async {
    await uruchom(tester);
    // Menu w oknie tylko na Linuksie; na macOS menu jest na pasku systemu.
    expect(
      find.byType(MenuBar),
      defaultTargetPlatform == TargetPlatform.linux
          ? findsOneWidget
          : findsNothing,
    );

    await wcisnij(tester, LogicalKeyboardKey.keyN);
    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.text('Nowe zadanie')),
      findsOneWidget,
    );
    await tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextField)),
      'Kupić chleb',
    );
    await tester.tap(find.descendant(of: dialog, matching: find.text('Dodaj')));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(
      [for (final z in serwer.zadania.values) z.title],
      ['Mleko', 'Kupić chleb'],
    );
    await rozbierz(tester);
  }, variant: linuxIMac);

  testWidgets('skrót ustawień zmienia adres, menu zna bieżący ekran', (
    tester,
  ) async {
    await uruchom(tester);
    await wcisnij(tester, LogicalKeyboardKey.comma);
    expect(find.widgetWithText(AppBar, 'Ustawienia'), findsOneWidget);
    expect(kontener.read(adresEkranuProvider).path, '/ustawienia');

    // Poza projektem nie ma czego synchronizować ani gdzie dodać zadania.
    await tester.tap(find.text('Zadania'));
    await tester.pumpAndSettle();
    MenuItemButton pozycja(String etykieta) =>
        tester.widget(find.widgetWithText(MenuItemButton, etykieta));
    expect(pozycja('Nowe zadanie').onPressed, isNull);
    expect(pozycja('Synchronizuj').onPressed, isNull);
    expect(pozycja('Projekty').onPressed, isNotNull);
    await rozbierz(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('bez prawa edycji: brak dialogu nowego zadania', (tester) async {
    await uruchom(tester, rola: ProjectRole.viewer);
    await wcisnij(tester, LogicalKeyboardKey.keyN);
    expect(find.byType(AlertDialog), findsNothing);
    await rozbierz(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
