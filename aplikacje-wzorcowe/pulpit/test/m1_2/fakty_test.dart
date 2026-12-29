import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/okno.dart';
import 'package:pulpit/m1_2/notatnik_z_menu.dart';

/// Przechwytuje wiadomości Menu.setMenus, które na macOS dostaje embedder.
List<List<Object?>> przechwycMenu(WidgetTester tester) {
  final wyslane = <List<Object?>>[];
  final komunikator = tester.binding.defaultBinaryMessenger;
  komunikator.setMockMethodCallHandler(SystemChannels.menu, (wywolanie) async {
    if (wywolanie.method == 'Menu.setMenus') {
      final okna = wywolanie.arguments as Map<Object?, Object?>;
      wyslane.add(okna['0'] as List<Object?>);
    }
    return null;
  });
  addTearDown(
    () => komunikator.setMockMethodCallHandler(SystemChannels.menu, null),
  );
  return wyslane;
}

/// Wszystkie pozycje menu, łącznie z podmenu, jedna po drugiej.
Iterable<Map<Object?, Object?>> pozycje(List<Object?> menu) sync* {
  for (final pozycja in menu.cast<Map<Object?, Object?>>()) {
    yield pozycja;
    yield* pozycje(pozycja['children'] as List? ?? const []);
  }
}

/// Pozycja menu o podanej etykiecie.
Map<Object?, Object?> znajdz(List<Object?> menu, String etykieta) =>
    pozycje(menu).singleWhere((pozycja) => pozycja['label'] == etykieta);

void main() {
  const macos = TargetPlatformVariant({TargetPlatform.macOS});

  testWidgets('PlatformMenuBar wysyła menu kanałem flutter/menu', (
    tester,
  ) async {
    final wyslane = przechwycMenu(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [oknoProvider.overrideWithValue(null)],
        child: const AplikacjaNotatnika(ekran: EkranNotatnika()),
      ),
    );

    final menu = wyslane.last;
    expect(
      [for (final m in menu) (m as Map)['label']],
      ['Notepad', 'File', 'View', 'Window'],
    );
    // Wyłączona pozycja i skrót: klawisz S (id 0x73) z Cmd (maska 1).
    expect(znajdz(menu, 'Save'), containsPair('enabled', false));
    expect(znajdz(menu, 'Save'), containsPair('shortcutTrigger', 0x73));
    expect(znajdz(menu, 'Save'), containsPair('shortcutModifiers', 1));
    // Zaznaczenia kanał nie przenosi: klucze pozycji to tylko te.
    expect(znajdz(menu, 'Hide notes list').keys.toSet(), {
      'id',
      'label',
      'enabled',
    });

    // Każda przebudowa menu to nowa wiadomość z całym drzewem.
    final przed = wyslane.length;
    await tester.enterText(find.byType(TextField), 'a');
    await tester.pump();
    expect(wyslane.length, przed + 1);
    expect(znajdz(wyslane.last, 'Save'), containsPair('enabled', true));
  }, variant: macos);

  testWidgets('po zmianie języka menu przychodzi po polsku', (tester) async {
    final wyslane = przechwycMenu(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [oknoProvider.overrideWithValue(null)],
        child: const AplikacjaNotatnika(ekran: EkranNotatnika()),
      ),
    );
    // Wybór „Polski” tak, jak zrobiłby to embedder po kliknięciu.
    final polski = znajdz(wyslane.last, 'Polski')['id']! as int;
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.menu.name,
      SystemChannels.menu.codec.encodeMethodCall(
        MethodCall('Menu.selectedCallback', polski),
      ),
      (_) {},
    );
    await tester.pump();

    expect(
      [for (final m in wyslane.last) (m as Map)['label']],
      ['Notatnik', 'Plik', 'Widok', 'Okno'],
    );
    expect(znajdz(wyslane.last, 'Polski'), containsPair('enabled', false));
  }, variant: macos);
}
