import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

part 'okno.g.dart';

/// Natywne okno aplikacji albo null (w testach okna nie ma).
@Riverpod(keepAlive: true)
Window? okno(Ref ref) => WindowManager.instance.getCurrent();

/// Najmniejsze okno (z ramką), w którym ekrany tablicy jeszcze się mieszczą.
const najmniejszeOkno = Size(640, 480);

/// Ile czekać po ostatnim ruchu okna, zanim zapiszemy jego stan.
const zwlokaZapisu = Duration(milliseconds: 500);

/// Stan okna między uruchomieniami: obszar treści sprzed maksymalizacji
/// i to, czy okno było zmaksymalizowane.
typedef StanOkna = ({Rect obszar, bool zmaksymalizowane});

const kluczStanuOkna = 'pulpit.okno';

/// Zapis w preferencjach: x, y, szerokość, wysokość i 1 albo 0.
List<String> doZapisu(StanOkna stan) => [
  for (final liczba in [
    stan.obszar.left,
    stan.obszar.top,
    stan.obszar.width,
    stan.obszar.height,
  ])
    '$liczba',
  stan.zmaksymalizowane ? '1' : '0',
];

/// Odczyt zapisu z [doZapisu]; null, gdy zapisu nie ma albo jest uszkodzony.
StanOkna? zZapisu(List<String>? zapis) {
  final liczby = zapis?.map(double.tryParse).toList();
  if (liczby == null || liczby.length != 5 || liczby.contains(null)) {
    return null;
  }
  final [x, y, szerokosc, wysokosc, maks] = liczby.cast<double>();
  if (szerokosc <= 0 || wysokosc <= 0) return null;
  return (
    obszar: Rect.fromLTWH(x, y, szerokosc, wysokosc),
    zmaksymalizowane: maks == 1,
  );
}

/// Przywraca stan okna z poprzedniego uruchomienia i zapisuje każdą zmianę.
Future<void> przygotujOkno(
  Window okno,
  SharedPreferencesAsync preferencje,
) async {
  okno.minimumSize = najmniejszeOkno.toNative();
  final zapisany = zZapisu(await preferencje.getStringList(kluczStanuOkna));
  var obszar = zapisany?.obszar;
  if (zapisany != null) {
    okno.contentBounds = zapisany.obszar.toNative();
    if (zapisany.zmaksymalizowane) okno.maximize();
  }
  Timer? zapis;
  okno.addListener((zdarzenie) {
    if (zdarzenie is! WindowMovedEvent &&
        zdarzenie is! WindowResizedEvent &&
        zdarzenie is! WindowMaximizedEvent &&
        zdarzenie is! WindowRestoredEvent) {
      return;
    }
    // Zapis po chwili spokoju: przeciąganie okna to dziesiątki zdarzeń.
    zapis?.cancel();
    zapis = Timer(zwlokaZapisu, () {
      if (okno.isFullScreen || okno.isMinimized) return;
      final zmaksymalizowane = okno.isMaximized;
      // Obszar zmaksymalizowanego okna to cały ekran; zostaje poprzedni,
      // do którego wróci okno po zdjęciu maksymalizacji.
      if (!zmaksymalizowane) obszar = okno.contentBounds.toRect();
      if (obszar case final obszar?) {
        unawaited(
          preferencje.setStringList(
            kluczStanuOkna,
            doZapisu((obszar: obszar, zmaksymalizowane: zmaksymalizowane)),
          ),
        );
      }
    });
  });
}
