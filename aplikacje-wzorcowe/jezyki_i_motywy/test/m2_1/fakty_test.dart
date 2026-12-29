import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:material_ui/material_ui.dart';

import 'pomocnicze.dart';

/// Współczynnik kontrastu WCAG dwóch kolorów (1–21).
double kontrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

void main() {
  final jasny = ColorScheme.fromSeed(seedColor: kolorZrodlowy);

  test('warianty fromSeed: primary w jasnej palecie', () {
    final primary = {
      for (final w in DynamicSchemeVariant.values)
        w.name: ColorScheme.fromSeed(
          seedColor: kolorZrodlowy,
          dynamicSchemeVariant: w,
        ).primary.toARGB32(),
    };
    expect(primary, {
      'tonalSpot': 0xFF3F5F90,
      'fidelity': 0xFF21569B,
      'monochrome': 0xFF000000,
      'neutral': 0xFF585E6B,
      'vibrant': 0xFF005DB6,
      'expressive': 0xFF3B6930,
      'content': 0xFF21569B,
      'rainbow': 0xFF275EA7,
      'fruitSalad': 0xFF006876,
    });
    // fidelity i content: primaryContainer to dokładnie kolor źródłowy.
    expect(
      ColorScheme.fromSeed(
        seedColor: kolorZrodlowy,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      ).primaryContainer,
      kolorZrodlowy,
    );
  });

  test('contrastLevel: kontrast onPrimary na primary', () {
    String dla(double poziom) {
      final s = ColorScheme.fromSeed(
        seedColor: kolorZrodlowy,
        contrastLevel: poziom,
      );
      return kontrast(s.onPrimary, s.primary).toStringAsFixed(2);
    }

    expect(
      [
        for (final p in [-1.0, 0.0, 0.5, 1.0]) dla(p),
      ],
      ['4.57', '6.46', '12.07', '13.93'],
    );
    final palety = [
      for (final p in [-1.0, 0.0, 0.5, 1.0])
        ColorScheme.fromSeed(seedColor: kolorZrodlowy, contrastLevel: p),
    ];
    expect(
      [for (final s in palety) s.primary.toARGB32()],
      [0xFF5675A8, 0xFF3F5F90, 0xFF113665, 0xFF002C5A],
    );
    expect(
      [
        for (final s in palety)
          kontrast(s.outline, s.surface).toStringAsFixed(2),
      ],
      ['2.02', '4.27', '7.45', '13.33'],
    );
  });

  test('ThemeData.textTheme nie ma rozmiarów, tylko kolor i krój', () {
    final styl = motyw(Brightness.light).textTheme.bodyMedium!;
    expect(styl.fontSize, isNull);
    expect(styl.fontFamily, 'Roboto');
    expect(styl.color, jasny.onSurface);
  });

  testWidgets('Theme.of dokłada geometrię z Typography', (tester) async {
    final context = await zbuduj(
      tester,
      motyw(Brightness.light),
      const SizedBox(),
    );
    final styl = Theme.of(context).textTheme.bodyMedium!;
    expect((styl.fontSize, styl.height, styl.letterSpacing), (14, 1.43, 0.25));
    expect(styl.color, jasny.onSurface);
  });

  testWidgets('arabski: geometria tall, ta sama co englishLike', (
    tester,
  ) async {
    final context = await zbuduj(
      tester,
      motyw(Brightness.light),
      const SizedBox(),
      jezyk: const Locale('ar'),
    );
    expect(
      MaterialLocalizations.of(context).scriptCategory,
      ScriptCategory.tall,
    );
    final t = Theme.of(context).typography;
    final e = t.englishLike, w = t.tall;
    for (final (a, b) in [
      (e.displayLarge, w.displayLarge),
      (e.titleMedium, w.titleMedium),
      (e.bodyMedium, w.bodyMedium),
      (e.labelSmall, w.labelSmall),
    ]) {
      expect(
        (a!.fontSize, a.height, a.fontWeight, a.letterSpacing),
        (b!.fontSize, b.height, b.fontWeight, b.letterSpacing),
      );
    }
    expect(t.dense.bodyMedium!.textBaseline, TextBaseline.ideographic);
  });

  test('copyWith(colorScheme:) nie przelicza tekstu ani tła', () {
    final ciemny = ColorScheme.fromSeed(
      seedColor: kolorZrodlowy,
      brightness: Brightness.dark,
    );
    final zly = motyw(Brightness.light).copyWith(colorScheme: ciemny);
    expect(zly.brightness, Brightness.dark);
    // Tekst nadal ciemny jak w jasnym motywie, tło ekranu nadal jasne.
    expect(zly.textTheme.bodyMedium!.color, jasny.onSurface);
    expect(zly.scaffoldBackgroundColor, jasny.surface);
    final dobry = ThemeData(colorScheme: ciemny);
    expect(dobry.textTheme.bodyMedium!.color, ciemny.onSurface);
    expect(dobry.scaffoldBackgroundColor, ciemny.surface);
  });

  group('FilledButton: skąd kolor tła', () {
    testWidgets('domyślnie primary, wyłączony onSurface 12%', (tester) async {
      await zbuduj(
        tester,
        motyw(Brightness.light),
        Column(
          children: [
            FilledButton(onPressed: () {}, child: const Text('a')),
            const FilledButton(onPressed: null, child: Text('b')),
          ],
        ),
      );
      expect(
        tloPrzycisku(tester, find.byType(FilledButton).at(0)),
        jasny.primary,
      );
      expect(
        tloPrzycisku(tester, find.byType(FilledButton).at(1)),
        jasny.onSurface.withAlpha(31), // 12% z 255, zaokrąglone,
      );
    });

    testWidgets('styleFrom zostawia wyłączony stan domyślnym', (tester) async {
      await zbuduj(
        tester,
        motyw(Brightness.light).copyWith(
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(backgroundColor: jasny.tertiary),
          ),
        ),
        const FilledButton(onPressed: null, child: Text('b')),
      );
      expect(
        tloPrzycisku(tester, find.byType(FilledButton)),
        jasny.onSurface.withAlpha(31), // 12% z 255, zaokrąglone,
      );
    });

    testWidgets('WidgetStatePropertyAll barwi także wyłączony', (tester) async {
      await zbuduj(
        tester,
        motyw(Brightness.light).copyWith(
          filledButtonTheme: FilledButtonThemeData(
            style: ButtonStyle(
              backgroundColor: WidgetStatePropertyAll(jasny.tertiary),
            ),
          ),
        ),
        const FilledButton(onPressed: null, child: Text('b')),
      );
      expect(tloPrzycisku(tester, find.byType(FilledButton)), jasny.tertiary);
    });

    testWidgets('style widgetu wygrywa z motywem komponentu', (tester) async {
      await zbuduj(
        tester,
        motyw(Brightness.light).copyWith(
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(backgroundColor: jasny.tertiary),
          ),
        ),
        FilledButton(
          onPressed: () {},
          style: FilledButton.styleFrom(backgroundColor: jasny.error),
          child: const Text('a'),
        ),
      );
      expect(tloPrzycisku(tester, find.byType(FilledButton)), jasny.error);
    });
  });

  group('textStyle przycisku w motywie', () {
    Future<TextStyle> stylNapisu(WidgetTester tester, TextStyle? styl) async {
      final baza = motyw(Brightness.light);
      await zbuduj(
        tester,
        baza.copyWith(
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(textStyle: styl),
          ),
        ),
        FilledButton(onPressed: () {}, child: const Text('a')),
      );
      return tester.renderObject<RenderParagraph>(find.text('a')).text.style!;
    }

    testWidgets('z surowego textTheme: bez rozmiaru i grubości', (
      tester,
    ) async {
      final baza = motyw(Brightness.light);
      final styl = await stylNapisu(tester, baza.textTheme.titleMedium);
      expect((styl.fontSize, styl.fontWeight), (null, null));
    });

    testWidgets('z typography: pełny titleMedium', (tester) async {
      final baza = motyw(Brightness.light);
      final styl = await stylNapisu(
        tester,
        baza.typography.englishLike.titleMedium,
      );
      expect((styl.fontSize, styl.fontWeight), (16, FontWeight.w500));
    });
  });
}
