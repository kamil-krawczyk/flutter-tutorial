import 'dart:io';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/l10n/app_localizations.dart';
import 'package:pulpit/m1_1/okno.dart';
import 'package:pulpit/m1_1/preferencje.dart';
import 'package:pulpit/m1_2/notatnik.dart';
import 'package:pulpit/m1_2/notatnik_z_menu.dart';
import 'package:pulpit/m1_5/upuszczanie.dart';
import 'package:pulpit/m2_1/notatnik_z_plikami.dart';
import 'package:pulpit/m2_1/ostatnie.dart';
import 'package:pulpit/m2_1/pliki_notatnika.dart';
import 'package:pulpit/m2_1/zapis.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'atrapa_okien.dart';

final l10n = lookupAppLocalizations(const Locale('en'));

/// Root (np. w kontenerze CI) czyta plik mimo `chmod 000`, więc testy
/// braku dostępu nie mają wtedy sensu (moduł 4.3).
final jakoRoot = Process.runSync('id', ['-u']).stdout.toString().trim() == '0';

Future<bool> nieNadpisuj(String nazwa) async => false;

Future<ProviderContainer> pokazNotatnik(
  WidgetTester tester,
  SharedPreferencesWithCache preferencje,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        oknoProvider.overrideWithValue(null),
        preferencjeProvider.overrideWithValue(preferencje),
      ],
      child: const AplikacjaNotatnika(
        ekran: UpuszczaniePlikow(child: EkranPlikow()),
      ),
    ),
  );
  await tester.pump();
  return ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
}

Future<SharedPreferencesWithCache> preferencjePlikow() =>
    SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {OstatnioOtwierane.klucz},
      ),
    );

/// Katalog z plikami testu; prawdziwe wejście i wyjście tylko w runAsync.
Future<Directory> katalogPlikow(WidgetTester tester) async {
  final katalog = (await tester.runAsync(
    () => Directory.systemTemp.createTemp('pliki'),
  ))!;
  addTearDown(() => katalog.deleteSync(recursive: true));
  return katalog;
}

void main() {
  const obie = TargetPlatformVariant({
    TargetPlatform.macOS,
    TargetPlatform.linux,
  });

  testWidgets('Cmd/Ctrl+O otwiera okno systemu z tekstami z tłumaczeń', (
    tester,
  ) async {
    final okna = atrapaOkien(null); // Anuluj
    await pokazNotatnik(tester, await preferencjePlikow());
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    final modyfikator = mac
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(modyfikator);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyO);
    await tester.sendKeyUpEvent(modyfikator);
    await tester.pump();

    final pytanie = okna.pytania.single;
    expect(pytanie.metoda, 'openFile');
    expect(pytanie.przycisk, 'Open');
    expect(pytanie.typy!.single.label, 'Notes (.txt, .md)');
    // XTypeGroup sam usuwa kropki z rozszerzeń.
    expect(pytanie.typy!.single.extensions, ['txt', 'md']);
    expect(pytanie.katalog, isNull);
  }, variant: obie);

  testWidgets('plik z \\r\\n: w edytorze \\n, na dysku znowu \\r\\n', (
    tester,
  ) async {
    final katalog = await katalogPlikow(tester);
    final sciezka = '${katalog.path}/windows.txt';
    await tester.runAsync(
      () => File(sciezka).writeAsString('pierwsza\r\ndruga\r\n'),
    );
    atrapaOkien(sciezka);
    final kontener = await pokazNotatnik(tester, await preferencjePlikow());
    final pliki = kontener.read(plikiNotatnikaProvider);

    await tester.runAsync(() => pliki.otworz(l10n));
    await tester.pump();
    expect(find.text('windows.txt'), findsOneWidget);
    final notatka = kontener.read(notatnikProvider).biezaca!;
    expect(notatka.tekst, 'pierwsza\ndruga\n');
    expect(notatka.niezapisana, isFalse);

    kontener.read(notatnikProvider.notifier).zmienTekst('pierwsza\ntrzecia\n');
    await tester.runAsync(() => pliki.zapisz(l10n, nieNadpisuj));
    final naDysku = await tester.runAsync(() => File(sciezka).readAsString());
    expect(naDysku, 'pierwsza\r\ntrzecia\r\n');
    expect(kontener.read(notatnikProvider).biezaca!.niezapisana, isFalse);
    // Zapis przez plik tymczasowy nie zostawia śmieci.
    expect(katalog.listSync().map((p) => p.path), [sciezka]);
  });

  testWidgets('Zapisz nowej notatki to Zapisz jako… z nazwą „Untitled 1.txt”', (
    tester,
  ) async {
    final katalog = await katalogPlikow(tester);
    final sciezka = '${katalog.path}/zakupy.txt';
    final okna = atrapaOkien(sciezka);
    final kontener = await pokazNotatnik(tester, await preferencjePlikow());
    kontener.read(notatnikProvider.notifier).zmienTekst('mleko\n');

    await tester.runAsync(
      () => kontener.read(plikiNotatnikaProvider).zapisz(l10n, nieNadpisuj),
    );
    await tester.pump();
    final pytanie = okna.pytania.single;
    expect(pytanie.metoda, 'getSaveLocation');
    expect(pytanie.nazwa, 'Untitled 1.txt');
    expect(pytanie.przycisk, 'Save');
    expect(
      await tester.runAsync(() => File(sciezka).readAsString()),
      'mleko\n',
    );
    expect(find.text('zakupy.txt'), findsOneWidget);
    expect(kontener.read(ostatnioOtwieraneProvider), [sciezka]);
  });

  testWidgets('Zapisz jako… na istniejący plik: Linux pyta, macOS nie', (
    tester,
  ) async {
    final katalog = await katalogPlikow(tester);
    final sciezka = '${katalog.path}/zakupy.txt';
    await tester.runAsync(() => File(sciezka).writeAsString('stary'));
    atrapaOkien(sciezka);
    final kontener = await pokazNotatnik(tester, await preferencjePlikow());
    kontener.read(notatnikProvider.notifier).zmienTekst('nowy');
    final pytania = <String>[];
    final pliki = kontener.read(plikiNotatnikaProvider);

    await tester.runAsync(
      () => pliki.zapiszJako(l10n, (nazwa) async {
        pytania.add(nazwa);
        return false; // Anuluj
      }),
    );
    final linux = defaultTargetPlatform == TargetPlatform.linux;
    expect(pytania, linux ? ['zakupy.txt'] : isEmpty);
    expect(
      await tester.runAsync(() => File(sciezka).readAsString()),
      linux ? 'stary' : 'nowy',
    );
  }, variant: obie);

  testWidgets('dialog o nadpisaniu: Zastąp daje true', (tester) async {
    await pokazNotatnik(tester, await preferencjePlikow());
    final odpowiedz = zapytajONadpisanie(
      tester.element(find.byType(Scaffold)),
      'zakupy.txt',
    );
    await tester.pumpAndSettle();
    expect(find.text('zakupy.txt already exists. Replace it?'), findsOneWidget);
    await tester.tap(find.text('Replace'));
    expect(await odpowiedz, isTrue);
  });

  testWidgets('ostatnie przeżywają restart i otwierają się bez okna', (
    tester,
  ) async {
    final katalog = await katalogPlikow(tester);
    final sciezka = '${katalog.path}/plan.md';
    await tester.runAsync(() => File(sciezka).writeAsString('# Plan\n'));
    final okna = atrapaOkien(sciezka);
    final preferencje = await preferencjePlikow();
    final pierwsze = await pokazNotatnik(tester, preferencje);
    await tester.runAsync(
      () => pierwsze.read(plikiNotatnikaProvider).otworz(l10n),
    );

    // „Restart”: nowe drzewo i kontener na tych samych preferencjach.
    await tester.pumpWidget(const SizedBox());
    okna.pytania.clear();
    final drugie = await pokazNotatnik(tester, preferencje);
    expect(drugie.read(ostatnioOtwieraneProvider), [sciezka]);
    await tester.runAsync(
      () => drugie.read(plikiNotatnikaProvider).otworzOstatni(l10n, sciezka),
    );
    expect(okna.pytania, isEmpty);
    expect(drugie.read(notatnikProvider).biezaca!.tekst, '# Plan\n');
  });

  testWidgets('ostatni bez dostępu: okno otwierania w jego katalogu', (
    tester,
  ) async {
    final katalog = await katalogPlikow(tester);
    final sciezka = '${katalog.path}/tajne.txt';
    await tester.runAsync(() => File(sciezka).writeAsString('tajne'));
    Process.runSync('chmod', ['000', sciezka]);
    addTearDown(() => Process.runSync('chmod', ['644', sciezka]));
    final okna = atrapaOkien(null); // użytkownik anuluje
    final kontener = await pokazNotatnik(tester, await preferencjePlikow());
    await kontener.read(ostatnioOtwieraneProvider.notifier).dodaj(sciezka);

    await tester.runAsync(
      () => kontener.read(plikiNotatnikaProvider).otworzOstatni(l10n, sciezka),
    );
    expect(okna.pytania.single.metoda, 'openFile');
    expect(okna.pytania.single.katalog, katalog.path);
    // Plik dalej jest na liście: brak dostępu to nie brak pliku.
    expect(kontener.read(ostatnioOtwieraneProvider), [sciezka]);
  }, skip: jakoRoot);

  testWidgets('ostatni, którego już nie ma, znika z listy z komunikatem', (
    tester,
  ) async {
    final katalog = await katalogPlikow(tester);
    final sciezka = '${katalog.path}/usuniety.txt';
    final kontener = await pokazNotatnik(tester, await preferencjePlikow());
    await kontener.read(ostatnioOtwieraneProvider.notifier).dodaj(sciezka);

    final blad = await tester.runAsync(
      () => kontener
          .read(plikiNotatnikaProvider)
          .otworzOstatni(l10n, sciezka)
          .then<Object?>((_) => null, onError: (Object e) => e),
    );
    expect(blad, isA<BladPliku>());
    expect(
      komunikatBledu(l10n, blad! as BladPliku),
      'usuniety.txt: No such file or directory',
    );
    expect(kontener.read(ostatnioOtwieraneProvider), isEmpty);
  });

  testWidgets('plik spoza UTF-8: błąd z nazwą pliku, bez nowej notatki', (
    tester,
  ) async {
    final katalog = await katalogPlikow(tester);
    final sciezka = '${katalog.path}/latin2.txt';
    // „Zażółć” w ISO-8859-2.
    await tester.runAsync(
      () => File(sciezka).writeAsBytes([0x5A, 0x61, 0xBF, 0xF3, 0xB3, 0xE6]),
    );
    atrapaOkien(sciezka);
    final kontener = await pokazNotatnik(tester, await preferencjePlikow());

    final blad = await tester.runAsync(
      () => kontener
          .read(plikiNotatnikaProvider)
          .otworz(l10n)
          .then<Object?>((_) => null, onError: (Object e) => e),
    );
    expect(blad, isA<BladPliku>());
    expect(
      komunikatBledu(l10n, blad! as BladPliku),
      'latin2.txt: not UTF-8 text',
    );
    expect(kontener.read(notatnikProvider).notatki, hasLength(1));
  });

  test('komunikat błędu systemu: nazwa pliku i powód', () {
    const blad = BladPliku(
      '/Users/ola/notatka.txt',
      PathAccessException(
        '/Users/ola/notatka.txt',
        OSError('Operation not permitted', 1),
        'Cannot open file',
      ),
    );
    expect(komunikatBledu(l10n, blad), 'notatka.txt: Operation not permitted');
  });

  test('zapiszAtomowo bez prawa zapisu w katalogu zapisuje wprost', () async {
    final katalog = await Directory.systemTemp.createTemp('atomowo');
    final plik = File('${katalog.path}/notatka.txt')
      ..writeAsStringSync('stary');
    Process.runSync('chmod', ['555', katalog.path]);
    addTearDown(() {
      Process.runSync('chmod', ['755', katalog.path]);
      katalog.deleteSync(recursive: true);
    });

    await zapiszAtomowo(plik.path, Uint8List.fromList('nowy'.codeUnits));
    expect(plik.readAsStringSync(), 'nowy');
  });
}
