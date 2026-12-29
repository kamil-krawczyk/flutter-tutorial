import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/m2_4/kontrast.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:material_ui/material_ui.dart';

/// Motywy rozpoznawane po kolorze primary.
final jasny = ThemeData(
  colorScheme: const ColorScheme.light(primary: Color(0xFF000001)),
);
final ciemny = ThemeData(
  colorScheme: const ColorScheme.dark(primary: Color(0xFF000002)),
);
final kontrastowyJasny = ThemeData(
  colorScheme: const ColorScheme.light(primary: Color(0xFF000003)),
);
final kontrastowyCiemny = ThemeData(
  colorScheme: const ColorScheme.dark(primary: Color(0xFF000004)),
);

/// Motyw, który MaterialApp poda ekranowi.
Future<ThemeData> wybranyMotyw(
  WidgetTester tester, {
  required ThemeMode tryb,
  required bool zKontrastowymCiemnym,
}) async {
  late ThemeData motyw;
  await tester.pumpWidget(
    MaterialApp(
      themeMode: tryb,
      theme: jasny,
      darkTheme: ciemny,
      highContrastTheme: kontrastowyJasny,
      highContrastDarkTheme: zKontrastowymCiemnym ? kontrastowyCiemny : null,
      home: Builder(
        builder: (context) {
          motyw = Theme.of(context);
          return const SizedBox();
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  return motyw;
}

void main() {
  group('skala tekstu', () {
    testWidgets('domyślnie systemowa bez skalowania, w teście 2.0', (
      tester,
    ) async {
      late TextScaler skala;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              skala = MediaQuery.textScalerOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(skala.toString(), 'SystemTextScaler (no scaling)');
      expect(skala.scale(14), 14);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pump();
      expect(skala.toString(), 'SystemTextScaler (2.0x)');
      expect(skala.scale(14), 28);
      expect(skala.clamp(maxScaleFactor: 1.5).scale(14), 21);
    });

    testWidgets('ikony nie rosną, chyba że applyTextScaling', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        const MaterialApp(
          home: Column(
            children: [
              Icon(Icons.star),
              IconTheme(
                data: IconThemeData(applyTextScaling: true),
                child: Icon(Icons.home),
              ),
            ],
          ),
        ),
      );
      expect(tester.getSize(find.byIcon(Icons.star)), const Size(24, 24));
      expect(tester.getSize(find.byIcon(Icons.home)), const Size(48, 48));
    });

    testWidgets('tytuł AppBar rośnie najwyżej do 1.34', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(appBar: AppBar(title: const Text('Tytuł'))),
        ),
      );
      final kontekst = tester.element(find.text('Tytuł'));
      expect(MediaQuery.textScalerOf(kontekst).scale(10), closeTo(13.4, 1e-9));
    });
  });

  group('wybór motywu w MaterialApp', () {
    for (final (tryb, zKontrastowymCiemnym, oczekiwany) in [
      (ThemeMode.light, true, kontrastowyJasny),
      (ThemeMode.dark, true, kontrastowyCiemny),
      // Pułapka: bez highContrastDarkTheme ciemny tryb bierze darkTheme.
      (ThemeMode.dark, false, ciemny),
    ]) {
      testWidgets('${tryb.name}, highContrastDarkTheme: '
          '$zKontrastowymCiemnym', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(highContrast: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        final motyw = await wybranyMotyw(
          tester,
          tryb: tryb,
          zKontrastowymCiemnym: zKontrastowymCiemnym,
        );
        expect(motyw.colorScheme.primary, oczekiwany.colorScheme.primary);
      });
    }

    testWidgets('MediaQuery nad MaterialApp też wybiera motyw', (tester) async {
      late ThemeData motyw;
      await tester.pumpWidget(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(highContrast: true),
            child: MaterialApp(
              theme: jasny,
              highContrastTheme: kontrastowyJasny,
              home: Builder(
                builder: (context) {
                  motyw = Theme.of(context);
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      );
      expect(motyw.colorScheme.primary, kontrastowyJasny.colorScheme.primary);
    });
  });

  testWidgets('boldText pogrubia Text, ale nie RichText', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(boldText: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            const Text('Text'),
            RichText(text: const TextSpan(text: 'RichText')),
          ],
        ),
      ),
    );
    final text = tester.renderObject<RenderParagraph>(find.text('Text'));
    final rich = tester.renderObject<RenderParagraph>(
      find.byType(RichText).last,
    );
    expect(text.text.style?.fontWeight, FontWeight.bold);
    expect(rich.text.style?.fontWeight, isNull);
  });

  group('rozmiary kontrolek', () {
    for (final (platforma, przycisk, ikona, pole) in [
      (TargetPlatform.android, 48.0, const Size(48, 48), const Size(48, 48)),
      (TargetPlatform.macOS, 32.0, const Size(40, 40), const Size(40, 40)),
      (TargetPlatform.linux, 32.0, const Size(40, 40), const Size(40, 40)),
    ]) {
      testWidgets(platforma.name, (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platforma),
            home: Material(
              child: Column(
                children: [
                  FilledButton(onPressed: () {}, child: const Text('a')),
                  IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
                  Checkbox(value: true, onChanged: (_) {}),
                ],
              ),
            ),
          ),
        );
        expect(tester.getSize(find.byType(FilledButton)).height, przycisk);
        expect(tester.getSize(find.byType(IconButton)), ikona);
        expect(tester.getSize(find.byType(Checkbox)), pole);
      });
    }
  });

  group('fokus', () {
    test('domyślna nakładka fokusu jest prawie niewidoczna', () {
      for (final jasnosc in Brightness.values) {
        final s = motyw(jasnosc).colorScheme;
        // FilledButton z fokusem: onPrimary 10% na primary.
        final filled = Color.alphaBlend(
          s.onPrimary.withValues(alpha: 0.1),
          s.primary,
        );
        // TextButton i OutlinedButton: primary 10% na surface.
        final text = Color.alphaBlend(
          s.primary.withValues(alpha: 0.1),
          s.surface,
        );
        expect(kontrast(filled, s.primary), lessThan(1.3));
        expect(kontrast(text, s.surface), lessThan(1.3));
      }
    });

    testWidgets('po Tab fokus jest widoczny dla klawiatury', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: FilledButton(onPressed: () {}, child: const Text('OK')),
            ),
          ),
        ),
      );
      expect(FocusManager.instance.highlightMode, FocusHighlightMode.touch);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        FocusManager.instance.highlightMode,
        FocusHighlightMode.traditional,
      );
      expect(Focus.of(tester.element(find.text('OK'))).hasFocus, isTrue);
    });
  });
}
