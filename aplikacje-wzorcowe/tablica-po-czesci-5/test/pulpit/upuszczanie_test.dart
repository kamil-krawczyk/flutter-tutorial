import 'dart:convert';
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:tablica/dane/api.dart';
import 'package:tablica/pulpit/upuszczanie.dart';
import 'package:tablica/sesja/sesja.dart';
import 'package:tablica/ui/aplikacja.dart';

import '../atrapa_serwera.dart';
import '../pomocnicze.dart';
import '../ui/projekt_koncowy_test.dart' show przygotujOkno;

/// Atrapa serwera z załącznikami zadania 1. Jak prawdziwy serwer przyjmuje
/// tylko PNG (rozpoznany po pierwszych bajtach), resztę odrzuca kodem 415.
class SerwerZZalacznikami {
  final atrapa = AtrapaSerwera()..dodajZadanie('Mleko');
  final zalaczniki = <Map<String, Object?>>[];

  Future<http.Response> obsluz(http.Request zapytanie) async {
    if (zapytanie.url.path != '/api/tasks/1/attachments') {
      return atrapa.obsluz(zapytanie);
    }
    if (zapytanie.method == 'GET') return odpowiedzJson(zalaczniki);
    // MockClient dostaje formularz multipart jako zwykłe bajty treści.
    final tresc = latin1.decode(zapytanie.bodyBytes);
    if (!tresc.contains('\x89PNG')) {
      return odpowiedzProblem(415, 'Unsupported Media Type');
    }
    final nazwa = RegExp(r'filename="([^"]+)"').firstMatch(tresc)!.group(1)!;
    final zalacznik = {
      'name': 'a1b2-$nazwa',
      'size': 2048,
      'contentType': 'image/png',
      'hasThumbnail': true,
    };
    zalaczniki.add(zalacznik);
    return odpowiedzJson(zalacznik, 201);
  }
}

void main() {
  late Directory katalog;

  setUp(() => katalog = Directory.systemTemp.createTempSync('upuszczanie'));
  tearDown(() => katalog.deleteSync(recursive: true));

  DropItemFile plik(String nazwa, List<int> bajty) {
    final sciezka = '${katalog.path}/$nazwa';
    File(sciezka).writeAsBytesSync(bajty);
    return DropItemFile(sciezka);
  }

  final png = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0];

  Future<ProviderContainer> zalogowany(SerwerZZalacznikami serwer) async {
    final kontener = ProviderContainer.test(
      retry: bezPonawiania,
      overrides: [polaczenieTestowe(serwer.obsluz), bazaTestowa()],
    );
    await kontener
        .read(sesjaProvider.notifier)
        .zaloguj('ala@example.com', AtrapaSerwera.haslo);
    return kontener;
  }

  test(
    'dolaczPliki: wysyła pliki, pomija katalogi, pilnuje rozmiaru',
    () async {
      final serwer = SerwerZZalacznikami();
      final api = (await zalogowany(serwer)).read(apiProvider);

      final wyslane = await dolaczPliki(api, 1, [
        plik('zdjecie.png', png),
        DropItemDirectory(katalog.path, const []),
      ]);
      expect(wyslane, 1);
      expect(serwer.zalaczniki.single['name'], 'a1b2-zdjecie.png');

      final duzy = plik('duzy.png', List.filled(najwiekszyZalacznik + 1, 0));
      await expectLater(
        dolaczPliki(api, 1, [duzy]),
        throwsA(isA<ZaDuzyPlik>()),
      );
      expect(serwer.zalaczniki, hasLength(1)); // za duży nie poszedł
    },
  );

  testWidgets('upuszczenie na otwarte zadanie: załącznik i komunikat', (
    tester,
  ) async {
    przygotujOkno(tester, 1280, '/projekty/1?zadanie=1');
    final serwer = SerwerZZalacznikami();
    final kontener = await zalogowany(serwer);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: kontener,
        child: AplikacjaTablicy(
          rama: (context, child) => UpuszczanieZalacznikow(child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Załączniki'), findsNothing); // pusta lista

    final cel = tester.widget<DropTarget>(find.byType(DropTarget));
    expect(cel.enable, isTrue);
    final miejsce = DropEventDetails(
      localPosition: Offset.zero,
      globalPosition: Offset.zero,
    );
    cel.onDragEntered!(miejsce);
    await tester.pump();
    expect(find.text('Upuść plik, aby dołączyć go do zadania'), findsOneWidget);

    Future<void> upusc(List<DropItem> pliki) async {
      cel.onDragExited!(miejsce);
      await tester.runAsync(() async {
        cel.onDragDone!(
          DropDoneDetails(
            files: pliki,
            localPosition: Offset.zero,
            globalPosition: Offset.zero,
          ),
        );
        // onDragDone nie zwraca Future: czekamy na prawdziwy odczyt pliku.
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
    }

    await upusc([plik('zdjecie.png', png)]);
    expect(find.text('Dołączono 1 plik'), findsOneWidget);
    expect(find.text('Załączniki'), findsOneWidget);
    expect(find.text('a1b2-zdjecie.png'), findsOneWidget);
    expect(find.text('2 KB'), findsOneWidget);

    // Typ rozpoznaje serwer, po zawartości: rozszerzenie nie pomoże.
    await upusc([plik('notatka.png', utf8.encode('to nie obraz'))]);
    expect(
      find.text(
        'Serwer przyjmuje tylko obrazy (PNG, JPEG, GIF, WebP) i pliki PDF',
      ),
      findsOneWidget,
    );
    await rozbierz(tester);
  });

  testWidgets('zadanie bez id z serwera: komunikat zamiast wysyłania', (
    tester,
  ) async {
    przygotujOkno(tester, 1280, '/projekty/1?zadanie=-1');
    final serwer = SerwerZZalacznikami();
    final kontener = await zalogowany(serwer);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: kontener,
        child: AplikacjaTablicy(
          rama: (context, child) => UpuszczanieZalacznikow(child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final cel = tester.widget<DropTarget>(find.byType(DropTarget));
    await tester.runAsync(() async {
      cel.onDragDone!(
        DropDoneDetails(
          files: [plik('zdjecie.png', png)],
          localPosition: Offset.zero,
          globalPosition: Offset.zero,
        ),
      );
    });
    await tester.pumpAndSettle();
    expect(
      find.text(
        'To zadanie nie dotarło jeszcze na serwer. '
        'Dołącz plik po synchronizacji.',
      ),
      findsOneWidget,
    );
    expect(serwer.zalaczniki, isEmpty);
    await rozbierz(tester);
  });

  testWidgets('bez otwartego zadania cel upuszczania jest wyłączony', (
    tester,
  ) async {
    przygotujOkno(tester, 1280, '/projekty/1');
    final kontener = await zalogowany(SerwerZZalacznikami());
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: kontener,
        child: AplikacjaTablicy(
          rama: (context, child) => UpuszczanieZalacznikow(child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<DropTarget>(find.byType(DropTarget)).enable, isFalse);
    await rozbierz(tester);
  });
}
