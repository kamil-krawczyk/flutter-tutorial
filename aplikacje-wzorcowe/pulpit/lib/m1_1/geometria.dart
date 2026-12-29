import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'preferencje.dart';

part 'geometria.g.dart';

/// Położenie i rozmiar treści okna z poprzedniego uruchomienia albo null.
@Riverpod(keepAlive: true)
class GeometriaOkna extends _$GeometriaOkna {
  static const klucz = 'okno.geometria';

  @override
  Rect? build() {
    final zapisana = ref.watch(preferencjeProvider).getStringList(klucz);
    final liczby = zapisana?.map(double.tryParse).toList();
    if (liczby == null || liczby.length != 4 || liczby.contains(null)) {
      return null;
    }
    final [x, y, szerokosc, wysokosc] = liczby.cast<double>();
    return Rect.fromLTWH(x, y, szerokosc, wysokosc);
  }

  Future<void> zapamietaj(Rect geometria) async {
    state = geometria;
    await ref.read(preferencjeProvider).setStringList(klucz, [
      for (final liczba in [
        geometria.left,
        geometria.top,
        geometria.width,
        geometria.height,
      ])
        '$liczba',
    ]);
  }
}
