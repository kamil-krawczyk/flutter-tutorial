import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulpit/m3_2/statystyki.dart';

/// Błędny ekran z ćwiczenia 2: domknięcie w Isolate.run czyta pole stanu.
class EkranZBledem extends StatefulWidget {
  const EkranZBledem({super.key});

  @override
  State<EkranZBledem> createState() => EkranZBledemState();
}

class EkranZBledemState extends State<EkranZBledem> {
  final _kontroler = TextEditingController(text: 'ala ma kota');

  Future<Statystyki> policzZle() =>
      Isolate.run(() => policzWC(_kontroler.text));

  Future<Statystyki> policzDobrze() {
    final tekst = _kontroler.text; // tylko String trafia do domknięcia
    return Isolate.run(() => policzWC(tekst));
  }

  @override
  void dispose() {
    _kontroler.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Material(child: TextField(controller: _kontroler));
}

void main() {
  test('białe znaki w C to dokładnie \\s z RegExp Darta (cały BMP)', () {
    final bialy = RegExp(r'\s');
    final rozne = <int>[];
    for (var znak = 0; znak <= 0xFFFF; znak++) {
      if (znak >= 0xD800 && znak <= 0xDFFF) continue; // połówki surogatów
      final tekst = 'a${String.fromCharCode(znak)}b';
      final wC = policzWC(tekst).slowa == 2;
      if (wC != bialy.hasMatch(String.fromCharCode(znak))) rozne.add(znak);
    }
    expect(rozne, isEmpty);
  });

  testWidgets('Isolate.run z polem stanu w domknięciu: błąd wysyłki', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: EkranZBledem()));
    final stan = tester.state<EkranZBledemState>(find.byType(EkranZBledem));
    Object? blad;
    await tester.runAsync(() async {
      try {
        await stan.policzZle();
      } catch (e) {
        blad = e;
      }
    });
    // Wysyłane jest całe this: stan, kontroler i przez słuchaczy drzewo
    // elementów, a w nim obiekty, których nie da się wysłać.
    expect(blad, isA<ArgumentError>());
    expect('$blad', contains('object is unsendable'));
    expect('$blad', contains('field this in EkranZBledemState.policzZle'));
    final dobrze = await tester.runAsync(stan.policzDobrze);
    expect(dobrze, const Statystyki(slowa: 3, linie: 1));
  });
}
