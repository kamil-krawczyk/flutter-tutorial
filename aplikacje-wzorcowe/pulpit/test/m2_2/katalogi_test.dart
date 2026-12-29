import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulpit/m2_2/katalogi.dart';
import 'package:pulpit/wspolne/aplikacja.dart';

void main() {
  testWidgets('nieznany katalog ma opis zamiast ścieżki', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          katalogiProvider.overrideWith(
            (ref) async => {
              Katalog.wsparcie: '/home/ola/.local/share/pl.tutorial.pulpit',
              Katalog.dokumenty: null,
            },
          ),
        ],
        child: const AplikacjaPrzykladu(ekran: EkranKatalogow()),
      ),
    );
    await tester.pump();
    expect(find.text('Application support'), findsOneWidget);
    expect(
      find.text('/home/ola/.local/share/pl.tutorial.pulpit'),
      findsOneWidget,
    );
    expect(find.text('Documents'), findsOneWidget);
    expect(find.text('(unknown)'), findsOneWidget);
  });
}
