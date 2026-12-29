import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/l10n/app_localizations.dart';
import 'package:pulpit/m1_1/preferencje.dart';
import 'package:pulpit/m1_2/notatnik.dart';
import 'package:pulpit/m2_1/ostatnie.dart';
import 'package:pulpit/m2_1/pliki_notatnika.dart';
import 'package:pulpit/m3_1/akcent.dart';
import 'package:pulpit/m3_1/zakladki.dart';
import 'package:pulpit/m3_1/zakladki_api.g.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Atrapa API z Pigeona: zakładka to bajty ścieżki, a [przeniesiony]
/// udaje plik przeniesiony w inne miejsce.
class AtrapaZakladek extends ZakladkiApi {
  AtrapaZakladek({this.linux = false, this.przeniesiony});

  final bool linux;
  final String? przeniesiony;
  final utworzone = <String>[];

  @override
  Future<Uint8List?> utworz(String sciezka) async {
    if (linux) return null; // Linux: zakładki nie są potrzebne
    utworzone.add(sciezka);
    return utf8.encode(sciezka);
  }

  @override
  Future<OtwartaZakladka> otworz(Uint8List zakladka) async {
    final sciezka = utf8.decode(zakladka);
    if (!File(przeniesiony ?? sciezka).existsSync()) {
      throw PlatformException(code: 'zakladka', message: 'brak pliku');
    }
    return OtwartaZakladka(
      sciezka: przeniesiony ?? sciezka,
      nieaktualna: przeniesiony != null,
    );
  }
}

final l10n = lookupAppLocalizations(const Locale('en'));
final komunikator =
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

Future<ProviderContainer> kontenerZakladek(ZakladkiApi api) async {
  final preferencje = await SharedPreferencesWithCache.create(
    cacheOptions: const SharedPreferencesWithCacheOptions(
      allowList: {OstatnioOtwierane.klucz, ZakladkiPlikow.klucz},
    ),
  );
  final kontener = ProviderContainer(
    overrides: [
      preferencjeProvider.overrideWithValue(preferencje),
      zakladkiApiProvider.overrideWithValue(api),
      plikiNotatnikaProvider.overrideWith(PlikiZZakladkami.new),
    ],
  );
  addTearDown(kontener.dispose);
  return kontener;
}

Future<String> plikTestowy(String nazwa) async {
  final katalog = await Directory.systemTemp.createTemp('zakladki');
  addTearDown(() => katalog.delete(recursive: true));
  final plik = File('${katalog.path}/$nazwa');
  await plik.writeAsString('mleko\n');
  return plik.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('akcent', () {
    // Atrapy kanałów z test() trzeba zdjąć samemu (testWidgets robi to sam).
    tearDown(() {
      komunikator.setMockMethodCallHandler(kanalAkcentu, null);
      komunikator.setMockStreamHandler(zmianyAkcentu, null);
    });

    test('kolor z metody pobierz, potem zmiany ze strumienia', () async {
      komunikator.setMockMethodCallHandler(
        kanalAkcentu,
        (wywolanie) async => wywolanie.method == 'pobierz' ? 0xFF62BA46 : null,
      );
      komunikator.setMockStreamHandler(
        zmianyAkcentu,
        MockStreamHandler.inline(
          onListen: (argumenty, zdarzenia) => zdarzenia.success(0xFFA550A7),
        ),
      );
      final kontener = ProviderContainer();
      addTearDown(kontener.dispose);
      final kolory = <Color?>[];
      kontener.listen(
        akcentSystemuProvider,
        (_, nowy) => kolory.add(nowy.value),
        fireImmediately: true,
      );
      await pumpEventQueue();
      expect(kolory, [null, const Color(0xFF62BA46), const Color(0xFFA550A7)]);
    });

    test('bez obsługi kanału: null zamiast wyjątku', () async {
      final kontener = ProviderContainer();
      addTearDown(kontener.dispose);
      kontener.listen(akcentSystemuProvider, (_, _) {});
      expect(await kontener.read(akcentSystemuProvider.future), isNull);
    });

    testWidgets('motyw notatnika z koloru akcentu', (tester) async {
      komunikator.setMockMethodCallHandler(
        kanalAkcentu,
        (_) async => 0xFF62BA46,
      );
      komunikator.setMockStreamHandler(
        zmianyAkcentu,
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
      await tester.pumpWidget(
        ProviderScope(
          child: NotatnikZAkcentem(
            ekran: Builder(
              builder: (context) => ColoredBox(
                key: const Key('kolor'),
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle(); // AnimatedTheme w MaterialApp
      final oczekiwany = ColorScheme.fromSeed(
        seedColor: const Color(0xFF62BA46),
      ).primary;
      expect(
        tester.widget<ColoredBox>(find.byKey(const Key('kolor'))).color,
        oczekiwany,
      );
    });
  });

  group('zakładki', () {
    test('wczytanie pliku zapamiętuje zakładkę w preferencjach', () async {
      final api = AtrapaZakladek();
      final kontener = await kontenerZakladek(api);
      final sciezka = await plikTestowy('lista.txt');
      await kontener.read(plikiNotatnikaProvider).wczytaj(sciezka);
      expect(api.utworzone, [sciezka]);
      final zapisane = kontener
          .read(preferencjeProvider)
          .getString(ZakladkiPlikow.klucz)!;
      expect(jsonDecode(zapisane), {
        sciezka: base64Encode(utf8.encode(sciezka)),
      });
    });

    test('Linux: utworz daje null, zostaje sama ścieżka', () async {
      final kontener = await kontenerZakladek(AtrapaZakladek(linux: true));
      final sciezka = await plikTestowy('lista.txt');
      await kontener.read(plikiNotatnikaProvider).wczytaj(sciezka);
      expect(kontener.read(zakladkiPlikowProvider), isEmpty);
      expect(kontener.read(ostatnioOtwieraneProvider), [sciezka]);
    });

    test('otwórz ostatni po „restarcie” idzie przez zakładkę', () async {
      final sciezka = await plikTestowy('lista.txt');
      final pierwszy = await kontenerZakladek(AtrapaZakladek());
      await pierwszy.read(plikiNotatnikaProvider).wczytaj(sciezka);
      // Nowy kontener na tych samych preferencjach, nowa atrapa.
      final api = AtrapaZakladek();
      final drugi = await kontenerZakladek(api);
      await drugi.read(plikiNotatnikaProvider).otworzOstatni(l10n, sciezka);
      expect(drugi.read(notatnikProvider).biezaca?.sciezka, sciezka);
      expect(api.utworzone, isEmpty); // zakładka była, nowej nie trzeba
    });

    test('zakładka bez pliku znika, plik też znika z ostatnich', () async {
      final kontener = await kontenerZakladek(AtrapaZakladek());
      final sciezka = await plikTestowy('lista.txt');
      await kontener.read(plikiNotatnikaProvider).wczytaj(sciezka);
      await File(sciezka).delete();
      await expectLater(
        kontener.read(plikiNotatnikaProvider).otworzOstatni(l10n, sciezka),
        throwsA(isA<BladPliku>()),
      );
      expect(kontener.read(zakladkiPlikowProvider), isEmpty);
      expect(kontener.read(ostatnioOtwieraneProvider), isEmpty);
    });
  });
}
