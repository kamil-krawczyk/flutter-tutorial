import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:strona/m2_4/dane.dart';
import 'package:strona/m2_4/magazyn.dart';
import 'package:strona/m2_4/notatki.dart';
import 'package:strona/wspolne/aplikacja.dart';

/// Magazyn przeglądarki z ustalonymi liczbami.
class AtrapaMagazynu implements MagazynPrzegladarki {
  var _trwaly = false;

  @override
  Future<({int zajete, int limit})> szacunek() async =>
      (zajete: 27175, limit: 10737418240);

  @override
  Future<bool> trwaly() async => _trwaly;

  @override
  Future<bool> poprosOTrwalosc() async => _trwaly = true;

  @override
  List<String> kluczeLocalStorage() => ['ulubione'];
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<void> uruchom(WidgetTester tester) async {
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
        child: const AplikacjaPrzykladu(ekran: EkranDanych()),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Drift zamyka strumień zapytania w następnym obiegu pętli zdarzeń
  // (Riverpod 2.5): drzewo trzeba rozebrać przed końcem testu.
  Future<void> rozbierz(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  }

  testWidgets('gwiazdka zapisuje ulubione w preferencjach', (tester) async {
    await uruchom(tester);
    await tester.tap(find.byTooltip('Add to favourites').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove from favourites'), findsOneWidget);
    expect(await SharedPreferencesAsync().getStringList('ulubione'), [
      'zupa-dyniowa',
    ]);
    await rozbierz(tester);
  });

  testWidgets('notatka trafia do bazy i na listę', (tester) async {
    await uruchom(tester);
    await tester.enterText(find.byType(TextField), 'Dynia z targu');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Dynia z targu'), findsOneWidget);
    await rozbierz(tester);
  });

  testWidgets('stan magazynu i prośba o trwałość', (tester) async {
    await uruchom(tester);
    expect(find.text('Used: 27 kB of 10,737 MB'), findsOneWidget);
    expect(find.text('Data protected from eviction: no'), findsOneWidget);
    await tester.tap(find.text('Request persistence'));
    await tester.pumpAndSettle();
    expect(find.text('Data protected from eviction: yes'), findsOneWidget);
    await rozbierz(tester);
  });
}
