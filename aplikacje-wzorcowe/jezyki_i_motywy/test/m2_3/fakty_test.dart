import 'package:flutter_test/flutter_test.dart';
import 'package:jezyki_i_motywy/l10n/app_localizations.dart';
import 'package:jezyki_i_motywy/wspolne/motyw.dart';
import 'package:jezyki_i_motywy/wspolne/tokeny.dart';
import 'package:material_ui/material_ui.dart';

import '../m2_1/fakty_test.dart' show kontrast;

/// Rozszerzenie z „leniwym” lerp: zawsze zwraca siebie.
class Leniwe extends ThemeExtension<Leniwe> {
  const Leniwe(this.kolor);

  final Color kolor;

  @override
  Leniwe copyWith({Color? kolor}) => Leniwe(kolor ?? this.kolor);

  @override
  Leniwe lerp(Leniwe? other, double t) => this;
}

/// Rozszerzenie z prawdziwym lerp, ale bez == i hashCode.
class BezRownosci extends ThemeExtension<BezRownosci> {
  const BezRownosci(this.kolor);

  final Color kolor;

  @override
  BezRownosci copyWith({Color? kolor}) => BezRownosci(kolor ?? this.kolor);

  @override
  BezRownosci lerp(BezRownosci? other, double t) =>
      BezRownosci(Color.lerp(kolor, other?.kolor ?? kolor, t)!);
}

/// Korzeń z trybem motywu w stanie: motywy daje [motywy] przy każdym build.
class Korzen extends StatefulWidget {
  const Korzen({super.key, required this.motywy, required this.dziecko});

  final (ThemeData, ThemeData) Function() motywy;
  final Widget dziecko;

  @override
  State<Korzen> createState() => KorzenState();
}

class KorzenState extends State<Korzen> {
  var tryb = ThemeMode.light;

  void ustaw(ThemeMode nowy) => setState(() => tryb = nowy);

  @override
  Widget build(BuildContext context) {
    final (jasny, ciemny) = widget.motywy();
    return MaterialApp(
      theme: jasny,
      darkTheme: ciemny,
      themeMode: tryb,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: widget.dziecko,
    );
  }
}

/// Liczniki wywołań build.
final budowania = <String, int>{};

class ZMotywem extends StatelessWidget {
  const ZMotywem({super.key});

  @override
  Widget build(BuildContext context) {
    budowania.update('z motywem', (n) => n + 1, ifAbsent: () => 1);
    return ColoredBox(color: Theme.of(context).colorScheme.surface);
  }
}

class BezMotywu extends StatelessWidget {
  const BezMotywu({super.key});

  @override
  Widget build(BuildContext context) {
    budowania.update('bez motywu', (n) => n + 1, ifAbsent: () => 1);
    return const SizedBox();
  }
}

class Ekran extends StatelessWidget {
  const Ekran({super.key});

  @override
  Widget build(BuildContext context) =>
      const Column(children: [ZMotywem(), BezMotywu()]);
}

KorzenState korzen(WidgetTester tester) =>
    tester.state<KorzenState>(find.byType(Korzen));

ThemeData motywEkranu(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(Ekran)));

void main() {
  final jasny = motyw(Brightness.light);
  final ciemny = motyw(Brightness.dark);
  Color tlo(double t) =>
      Color.lerp(jasny.colorScheme.surface, ciemny.colorScheme.surface, t)!;

  testWidgets('MaterialApp domyślnie: 200 ms, liniowo', (tester) async {
    await tester.pumpWidget(
      Korzen(motywy: () => (jasny, ciemny), dziecko: const Ekran()),
    );
    korzen(tester).ustaw(ThemeMode.dark);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(motywEkranu(tester).colorScheme.surface, tlo(0.25));
    await tester.pump(const Duration(milliseconds: 50));
    expect(motywEkranu(tester).colorScheme.surface, tlo(0.5));
    await tester.pump(const Duration(milliseconds: 100));
    expect(motywEkranu(tester).colorScheme, ciemny.colorScheme);
  });

  test('ThemeData.lerp: co się przenika, a co przeskakuje w połowie', () {
    final a = jasny.copyWith(
      platform: TargetPlatform.android,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      inputDecorationTheme: const InputDecorationThemeData(filled: false),
    );
    final b = ciemny.copyWith(
      platform: TargetPlatform.macOS,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      inputDecorationTheme: const InputDecorationThemeData(filled: true),
      extensions: [
        ciemny.extension<KoloryStatusow>()!,
        Wymiary.standardowe.copyWith(promienDuzy: 32),
      ],
    );
    final przed = ThemeData.lerp(a, b, 0.49);
    final po = ThemeData.lerp(a, b, 0.5);
    // Przeskakują w połowie:
    expect(przed.brightness, Brightness.light);
    expect(po.brightness, Brightness.dark);
    expect(przed.platform, TargetPlatform.android);
    expect(po.platform, TargetPlatform.macOS);
    expect(przed.materialTapTargetSize, MaterialTapTargetSize.padded);
    expect(po.materialTapTargetSize, MaterialTapTargetSize.shrinkWrap);
    expect(przed.inputDecorationTheme.filled, isFalse);
    expect(po.inputDecorationTheme.filled, isTrue);
    // Przenikają się: kolory, style tekstu, rozszerzenia.
    expect(przed.colorScheme.surface, tlo(0.49));
    expect(
      przed.textTheme.bodyMedium!.color,
      Color.lerp(
        jasny.textTheme.bodyMedium!.color,
        ciemny.textTheme.bodyMedium!.color,
        0.49,
      ),
    );
    expect(po.extension<Wymiary>()!.promienDuzy, 24);
  });

  test('w połowie przejścia tekst ginie na tle', () {
    Color pol(Color a, Color b) => Color.lerp(a, b, 0.5)!;
    final tekst = pol(
      jasny.colorScheme.onSurface,
      ciemny.colorScheme.onSurface,
    );
    final tlo = pol(jasny.colorScheme.surface, ciemny.colorScheme.surface);
    expect(kontrast(tekst, tlo), lessThan(1.2));
    expect(
      kontrast(jasny.colorScheme.onSurface, jasny.colorScheme.surface),
      greaterThan(15),
    );
  });

  testWidgets('lerp zwracające this: tokeny przeskakują na końcu', (
    tester,
  ) async {
    const bialy = Leniwe(Color(0xFFFFFFFF));
    const czarny = Leniwe(Color(0xFF000000));
    await tester.pumpWidget(
      Korzen(
        motywy: () => (
          jasny.copyWith(extensions: [bialy]),
          ciemny.copyWith(extensions: [czarny]),
        ),
        dziecko: const Ekran(),
      ),
    );
    korzen(tester).ustaw(ThemeMode.dark);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 190));
    expect(motywEkranu(tester).colorScheme.surface, tlo(0.95));
    expect(motywEkranu(tester).extension<Leniwe>(), bialy);
    await tester.pump(const Duration(milliseconds: 10));
    // Tween.transform(1.0) zwraca motyw docelowy, a nie wynik lerp.
    expect(motywEkranu(tester).extension<Leniwe>(), czarny);
  });

  testWidgets('rozszerzenie bez ==: każda przebudowa korzenia to animacja', (
    tester,
  ) async {
    // Nowa instancja rozszerzenia bez == przy każdym build.
    await tester.pumpWidget(
      Korzen(
        motywy: () => (
          jasny.copyWith(extensions: [BezRownosci(jasny.colorScheme.primary)]),
          ciemny,
        ),
        dziecko: const Ekran(),
      ),
    );
    budowania.clear();
    korzen(tester).ustaw(ThemeMode.light); // ten sam tryb, nowy build
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.hasRunningAnimations, isTrue);
    for (var i = 0; i < 13; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.hasRunningAnimations, isFalse);
    expect(budowania['z motywem'], 13);

    // motyw() z == w rozszerzeniach: równy motyw, bez animacji.
    await tester.pumpWidget(
      Korzen(
        key: UniqueKey(),
        motywy: () => (motyw(Brightness.light), motyw(Brightness.dark)),
        dziecko: const Ekran(),
      ),
    );
    budowania.clear();
    korzen(tester).ustaw(ThemeMode.light);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(budowania['z motywem'], isNull);
  });

  testWidgets('disableAnimations: AnimationController skraca czas do 5%', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      Korzen(motywy: () => (jasny, ciemny), dziecko: const Ekran()),
    );
    // MediaQuery z widgetu View: dostępne także nad MaterialApp.
    expect(
      MediaQuery.disableAnimationsOf(tester.element(find.byType(Korzen))),
      isTrue,
    );
    korzen(tester).ustaw(ThemeMode.dark);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 5));
    expect(motywEkranu(tester).colorScheme.surface, tlo(0.5));
    await tester.pump(const Duration(milliseconds: 5)); // 200 ms × 0,05
    expect(motywEkranu(tester).colorScheme, ciemny.colorScheme);
  });

  testWidgets(
    'tekst bez stylu goni motyw: AnimatedDefaultTextStyle w Material',
    (tester) async {
      await tester.pumpWidget(
        Korzen(motywy: () => (jasny, ciemny), dziecko: const EkranZTekstem()),
      );
      Color? kolorTekstu() => DefaultTextStyle.of(
        tester.element(find.text('Ukończono 5 z 9 zadań')),
      ).style.color;
      final docelowy = ciemny.textTheme.bodyMedium!.color;
      korzen(tester).ustaw(ThemeMode.dark);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final scaffold = tester.element(find.byType(Scaffold));
      expect(Theme.of(scaffold).colorScheme, ciemny.colorScheme);
      expect(
        kolorTekstu(),
        isNot(docelowy),
      ); // motyw już ciemny, tekst jeszcze nie
      await tester.pump(const Duration(milliseconds: 200));
      expect(kolorTekstu(), docelowy);
    },
  );

  testWidgets('w czasie przejścia przebudowują się widgety zależne od Theme', (
    tester,
  ) async {
    await tester.pumpWidget(
      Korzen(motywy: () => (jasny, ciemny), dziecko: const Ekran()),
    );
    budowania.clear();
    korzen(tester).ustaw(ThemeMode.dark);
    // 200 ms w klatkach po 16 ms, jak przy 60 Hz.
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.hasRunningAnimations, isFalse);
    expect(budowania['z motywem'], 13);
    expect(budowania['bez motywu'], isNull);
  });
}

/// Tekst bez stylu w Scaffold: kolor bierze z DefaultTextStyle.
class EkranZTekstem extends StatelessWidget {
  const EkranZTekstem({super.key});

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Text('Ukończono 5 z 9 zadań'));
}
