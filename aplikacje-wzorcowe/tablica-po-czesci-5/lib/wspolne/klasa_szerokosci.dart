import 'package:flutter/widgets.dart';

/// Klasy szerokości okna z Material 3 (część 1, moduł 2.3).
enum KlasaSzerokosci { waska, srednia, szeroka }

/// Granice: poniżej 600 px wąska, poniżej 840 px średnia, dalej szeroka.
KlasaSzerokosci klasaSzerokosci(double szerokosc) => switch (szerokosc) {
  < 600 => KlasaSzerokosci.waska,
  < 840 => KlasaSzerokosci.srednia,
  _ => KlasaSzerokosci.szeroka,
};

/// Klasa okna, w którym stoi [context].
KlasaSzerokosci klasaOkna(BuildContext context) =>
    klasaSzerokosci(MediaQuery.sizeOf(context).width);
