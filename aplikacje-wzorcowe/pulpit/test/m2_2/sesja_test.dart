import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulpit/m1_2/notatnik.dart';
import 'package:pulpit/m2_2/autozapis.dart';
import 'package:pulpit/m2_2/sesja.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late File plik;
  late ProviderContainer kontener;

  setUp(() {
    final katalog = Directory.systemTemp.createTempSync('sesja');
    addTearDown(() => katalog.deleteSync(recursive: true));
    plik = File('${katalog.path}/sesja.json');
    kontener = ProviderContainer(
      overrides: [plikSesjiProvider.overrideWithValue(plik)],
    );
    addTearDown(kontener.dispose);
  });

  test('sesja w wersji 2 wraca bez zmian', () {
    const stan = StanNotatnika(
      notatki: [
        Notatka(numer: 1, tekst: 'a', zapisany: 'a', sciezka: '/x/a.txt'),
        Notatka(numer: 3, tekst: 'b\nc', koniecLinii: '\r\n'),
      ],
      wybrana: 1,
    );
    final odczyt = odczytajSesje(sesjaDoJson(stan));
    final notatki = (odczyt as Przywrocona).stan.notatki;
    expect(odczyt.stan.wybrana, 1);
    expect([for (final n in notatki) n.numer], [1, 3]);
    expect(notatki[0].sciezka, '/x/a.txt');
    expect(notatki[1].koniecLinii, '\r\n');
    expect(notatki[1].niezapisana, isTrue);
  });

  test('sesja w wersji 1 przechodzi migrację', () {
    final odczyt = odczytajSesje('{"wersja": 1, "notatki": ["zakupy", ""]}');
    final stan = (odczyt as Przywrocona).stan;
    expect(
      [for (final n in stan.notatki) (n.numer, n.tekst)],
      [(1, 'zakupy'), (2, '')],
    );
    expect(stan.wybrana, 0);
    expect(stan.notatki[0].sciezka, isNull);
  });

  test('uszkodzona sesja to brak sesji', () {
    expect(
      odczytajSesje('{"wersja": 2, "notatki": [{"numer": 1}]}'),
      isA<BrakSesji>(),
    );
    expect(odczytajSesje('{"wersja": 1, "notatki": 5}'), isA<BrakSesji>());
    expect(odczytajSesje('{"notatki": []}'), isA<BrakSesji>());
    expect(odczytajSesje('nie json'), isA<BrakSesji>());
  });

  test('autozapis zapisuje sesję sekundę po zmianie', () async {
    expect(await przywrocSesje(kontener), isA<BrakSesji>());
    kontener.read(notatnikProvider.notifier).zmienTekst('ala');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(plik.existsSync(), isFalse);
    await Future<void>.delayed(Autozapis.opoznienie);
    final stan = (odczytajSesje(plik.readAsStringSync()) as Przywrocona).stan;
    expect(stan.biezaca!.tekst, 'ala');
  });

  test('prośba o wyjście zapisuje sesję od razu', () async {
    await przywrocSesje(kontener);
    kontener.read(notatnikProvider.notifier).zmienTekst('ostatnie słowo');
    final odpowiedz = Completer<ByteData?>();
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          SystemChannels.platform.name,
          SystemChannels.platform.codec.encodeMethodCall(
            const MethodCall('System.requestAppExit'),
          ),
          odpowiedz.complete,
        );
    final wynik = SystemChannels.platform.codec.decodeEnvelope(
      (await odpowiedz.future)!,
    );
    expect(wynik, {'response': 'exit'});
    expect(plik.readAsStringSync(), contains('ostatnie słowo'));
  });

  test('przywrócona sesja trafia do notatnika', () async {
    plik.writeAsStringSync('{"wersja": 1, "notatki": ["z wczoraj"]}');
    await przywrocSesje(kontener);
    expect(kontener.read(notatnikProvider).biezaca!.tekst, 'z wczoraj');
  });

  test('sesji z nowszej wersji nie nadpisuje', () async {
    const nowsza = '{"wersja": 3, "okna": []}';
    plik.writeAsStringSync(nowsza);
    expect(await przywrocSesje(kontener), isA<NowszaWersja>());
    kontener.read(notatnikProvider.notifier).zmienTekst('ala');
    await Future<void>.delayed(
      Autozapis.opoznienie + const Duration(milliseconds: 300),
    );
    expect(plik.readAsStringSync(), nowsza);
  });

  test('plik sesji, który nie jest UTF-8, to brak sesji', () async {
    plik.writeAsBytesSync([0x7B, 0xBF, 0x7D]);
    expect(await przywrocSesje(kontener), isA<BrakSesji>());
  });
}
