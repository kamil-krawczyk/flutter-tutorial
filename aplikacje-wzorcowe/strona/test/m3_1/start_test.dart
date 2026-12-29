import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:strona/m2_4/magazyn.dart';
import 'package:strona/m2_4/notatki.dart';
import 'package:strona/m3_1/odroczony.dart';
import 'package:strona/m3_1/start.dart';
import 'package:strona/wspolne/aplikacja.dart';

/// Magazyn przeglądarki z ustalonymi liczbami (w maszynie wirtualnej
/// navigator.storage nie istnieje).
class AtrapaMagazynu implements MagazynPrzegladarki {
  @override
  Future<({int zajete, int limit})> szacunek() async => (zajete: 0, limit: 1);

  @override
  Future<bool> trwaly() async => false;

  @override
  Future<bool> poprosOTrwalosc() async => false;

  @override
  List<String> kluczeLocalStorage() => [];
}

void main() {
  testWidgets('Odroczony: kółko, potem ekran', (tester) async {
    final pobieranie = Completer<void>();
    await tester.pumpWidget(
      AplikacjaPrzykladu(
        ekran: Odroczony(
          zaladuj: () => pobieranie.future,
          buduj: (context) => const Text('gotowe'),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pobieranie.complete();
    await tester.pump();
    expect(find.text('gotowe'), findsOneWidget);
  });

  testWidgets('Odroczony: błąd pobierania i ponowienie', (tester) async {
    var proby = 0;
    await tester.pumpWidget(
      AplikacjaPrzykladu(
        ekran: Odroczony(
          zaladuj: () async {
            if (++proby == 1) throw DeferredLoadException('brak sieci');
          },
          buduj: (context) => const Text('gotowe'),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Could not download this part of the app.'), findsOne);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();
    expect(find.text('gotowe'), findsOneWidget);
    expect(proby, 2);
  });

  testWidgets('EkranStartu otwiera ekran z biblioteki odroczonej', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          magazynProvider.overrideWithValue(AtrapaMagazynu()),
          bazaProvider.overrideWith((ref) {
            final baza = BazaNotatek(NativeDatabase.memory());
            ref.onDispose(baza.close);
            return baza;
          }),
        ],
        child: const AplikacjaPrzykladu(ekran: EkranStartu()),
      ),
    );
    expect(find.text('Zupa dyniowa'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.storage));
    await tester.pumpAndSettle();
    expect(find.text('Notes (drift)'), findsOneWidget);
    // Drift zamyka strumień zapytania w następnym obiegu pętli zdarzeń.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });
}
