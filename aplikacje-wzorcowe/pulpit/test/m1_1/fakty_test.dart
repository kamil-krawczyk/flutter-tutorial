import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/wspolne/aplikacja.dart';

void main() {
  testWidgets('onGenerateTitle wysyła tytuł kanałem platformy', (tester) async {
    final wywolania = <MethodCall>[];
    final komunikator = tester.binding.defaultBinaryMessenger;
    komunikator.setMockMethodCallHandler(SystemChannels.platform, (
      wywolanie,
    ) async {
      wywolania.add(wywolanie);
      return null;
    });
    addTearDown(
      () => komunikator.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      const ProviderScope(child: AplikacjaPrzykladu(ekran: Placeholder())),
    );

    // Tę wiadomość obsługuje web (tytuł karty); embeddery macOS i Linuksa
    // jej nie znają, więc tytuł okna się nie zmienia.
    final tytul = wywolania.singleWhere(
      (wywolanie) =>
          wywolanie.method == 'SystemChrome.setApplicationSwitcherDescription',
    );
    expect((tytul.arguments as Map)['label'], 'Notepad');
  });
}
