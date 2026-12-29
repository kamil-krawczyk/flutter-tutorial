import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:strona/m2_3/api_tablicy.dart';
import 'package:strona/m2_3/siec.dart';
import 'package:strona/wspolne/aplikacja.dart';

Future<void> uruchom(WidgetTester tester, MockClientHandler serwer) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [klientHttpProvider.overrideWithValue(MockClient(serwer))],
      child: const AplikacjaPrzykladu(ekran: EkranSieci()),
    ),
  );
}

void main() {
  testWidgets('odpowiedź: kod i nagłówki widoczne dla Darta', (tester) async {
    await uruchom(
      tester,
      (_) async => http.Response(
        '{}',
        200,
        headers: {'etag': 'W/"1"', 'content-type': 'application/json'},
      ),
    );
    await tester.tap(find.text('API version'));
    await tester.pump();
    expect(
      find.text('GET /api/info → 200: content-type, etag'),
      findsOneWidget,
    );
  });

  testWidgets('błąd sieci albo CORS: komunikat ClientException', (
    tester,
  ) async {
    await uruchom(
      tester,
      (zapytanie) async =>
          throw http.ClientException('Failed to fetch', zapytanie.url),
    );
    await tester.tap(find.text('Projects'));
    await tester.pump();
    expect(
      find.text('GET /api/projects: no response (Failed to fetch)'),
      findsOneWidget,
    );
  });
}
