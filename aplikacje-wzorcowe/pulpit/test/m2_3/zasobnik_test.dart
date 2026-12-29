import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m1_1/okno.dart';
import 'package:pulpit/m1_2/notatnik.dart';
import 'package:pulpit/m1_2/notatnik_z_menu.dart';
import 'package:pulpit/m1_2/ustawienia.dart';
import 'package:pulpit/m2_3/ikona_zasobnika.dart';
import 'package:pulpit/m2_3/zasobnik.dart';

/// Atrapa ikony: zapamiętuje ostatnią podpowiedź i menu.
class AtrapaIkony implements IkonaZasobnika {
  String? podpowiedz;
  List<PozycjaMenu?> menu = const [];

  @override
  void ustaw({required String podpowiedz, required List<PozycjaMenu?> menu}) {
    this.podpowiedz = podpowiedz;
    this.menu = menu;
  }

  List<String?> get etykiety => [for (final p in menu) p?.etykieta];

  void wybierz(String etykieta) =>
      menu.firstWhere((p) => p?.etykieta == etykieta)!.wybierz();
}

void main() {
  late AtrapaIkony ikona;
  late ProviderContainer kontener;

  Future<void> pokaz(WidgetTester tester) async {
    ikona = AtrapaIkony();
    kontener = ProviderContainer(
      overrides: [
        ikonaZasobnikaProvider.overrideWithValue(ikona),
        oknoProvider.overrideWithValue(null), // w teście nie ma okna
      ],
    );
    addTearDown(kontener.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: kontener,
        child: const AplikacjaNotatnika(
          ekran: Zasobnik(child: SizedBox.shrink()),
        ),
      ),
    );
  }

  testWidgets('menu i podpowiedź po angielsku, potem po polsku', (
    tester,
  ) async {
    await pokaz(tester);
    expect(ikona.etykiety, ['Show Notepad', 'New note', null, 'Quit Notepad']);
    expect(ikona.podpowiedz, 'Notepad: all saved');

    kontener.read(jezykAplikacjiProvider.notifier).ustaw(const Locale('pl'));
    await tester.pump();
    expect(ikona.etykiety, [
      'Pokaż notatnik',
      'Nowa notatka',
      null,
      'Zakończ Notatnik',
    ]);
    expect(ikona.podpowiedz, 'Notatnik: wszystko zapisane');
  });

  testWidgets('podpowiedź liczy niezapisane notatki', (tester) async {
    await pokaz(tester);
    kontener.read(jezykAplikacjiProvider.notifier).ustaw(const Locale('pl'));
    final notatnik = kontener.read(notatnikProvider.notifier);
    for (var i = 0; i < 5; i++) {
      notatnik.zmienTekst('tekst $i');
      await tester.pump();
      expect(
        ikona.podpowiedz,
        [
          'Notatnik: 1 niezapisana notatka',
          'Notatnik: 2 niezapisane notatki',
          'Notatnik: 3 niezapisane notatki',
          'Notatnik: 4 niezapisane notatki',
          'Notatnik: 5 niezapisanych notatek',
        ][i],
      );
      notatnik.nowa();
    }
  });

  testWidgets('„New note” z menu ikony dodaje notatkę', (tester) async {
    await pokaz(tester);
    ikona.wybierz('New note');
    expect(kontener.read(notatnikProvider).notatki, hasLength(2));
  });
}
