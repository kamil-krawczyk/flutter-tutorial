import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulpit/m3_1/akcent.dart';
import 'package:pulpit/m3_1/zakladki_api.g.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final komunikator =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  test('kodek standardowy: mapy i listy wracają bez typów', () {
    const kodek = StandardMethodCodec();
    final dane = kodek.encodeSuccessEnvelope({
      'a': 1,
      'lista': [1, 2],
      'duza': 0xFF007AFF,
      'bajty': Uint8List.fromList([1, 2]),
    });
    final wynik = kodek.decodeEnvelope(dane) as Map;
    expect(wynik, isA<Map<Object?, Object?>>());
    expect(wynik, isNot(isA<Map<String, Object?>>()));
    expect(wynik['lista'], isA<List<Object?>>());
    expect(wynik['duza'], 0xFF007AFF);
    expect(wynik['bajty'], isA<Uint8List>());
  });

  test('invokeMethod<Map<String, int>> nie rzutuje mapy z kanału', () async {
    const kanal = MethodChannel('fakty/mapa');
    komunikator.setMockMethodCallHandler(kanal, (_) async => {'a': 1});
    await expectLater(
      kanal.invokeMethod<Map<String, int>>('daj'),
      throwsA(isA<TypeError>()),
    );
    expect(await kanal.invokeMapMethod<String, int>('daj'), {'a': 1});
  });

  test('bez obsługi po drugiej stronie: MissingPluginException', () async {
    const kanal = MethodChannel('fakty/nikt');
    await expectLater(
      kanal.invokeMethod<void>('cokolwiek'),
      throwsA(isA<MissingPluginException>()),
    );
  });

  test('FlutterMethodNotImplemented to też MissingPluginException', () async {
    const kanal = MethodChannel('fakty/nieznana');
    komunikator.setMockMethodCallHandler(
      kanal,
      (_) async => throw MissingPluginException(),
    );
    await expectLater(
      kanal.invokeMethod<void>('nieznana'),
      throwsA(isA<MissingPluginException>()),
    );
  });

  test('błąd z kodu natywnego: PlatformException z kodem', () async {
    const kanal = MethodChannel('fakty/blad');
    komunikator.setMockMethodCallHandler(
      kanal,
      (_) async => throw PlatformException(code: 'dostep', message: '/a.txt'),
    );
    await expectLater(
      kanal.invokeMethod<void>('x'),
      throwsA(
        isA<PlatformException>()
            .having((e) => e.code, 'code', 'dostep')
            .having((e) => e.message, 'message', '/a.txt'),
      ),
    );
  });

  test('Pigeon bez obsługi: PlatformException channel-error', () async {
    await expectLater(
      ZakladkiApi().utworz('/a.txt'),
      throwsA(
        isA<PlatformException>().having((e) => e.code, 'code', 'channel-error'),
      ),
    );
  });

  test(
    'Riverpod 3: strumień bez słuchacza nie da pierwszej wartości',
    () async {
      komunikator.setMockMethodCallHandler(
        kanalAkcentu,
        (_) async => 0xFF112233,
      );
      final bez = ProviderContainer();
      addTearDown(bez.dispose);
      await expectLater(
        bez
            .read(akcentSystemuProvider.future)
            .timeout(const Duration(milliseconds: 200)),
        throwsA(isA<TimeoutException>()),
      );
      final ze = ProviderContainer();
      addTearDown(ze.dispose);
      ze.listen(akcentSystemuProvider, (_, _) {});
      expect(
        await ze.read(akcentSystemuProvider.future),
        const Color(0xFF112233),
      );
    },
  );
}
