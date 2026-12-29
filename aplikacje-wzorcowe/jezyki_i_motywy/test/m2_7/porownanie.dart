import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Porównanie, które przepuszcza obraz, gdy różni się najwyżej
/// [tolerancja] pikseli (ułamek 0–1). Wzór z dokumentacji
/// goldenFileComparator w flutter_test.
class PorownanieZTolerancja extends LocalFileComparator {
  PorownanieZTolerancja(super.testFile, {required this.tolerancja})
    : assert(tolerancja >= 0 && tolerancja <= 1);

  final double tolerancja;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final wynik = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (wynik.passed || wynik.diffPercent <= tolerancja) {
      wynik.dispose();
      return true;
    }
    final blad = await generateFailureOutput(wynik, golden, basedir);
    wynik.dispose();
    throw FlutterError(blad);
  }
}

/// Ułamek pikseli, którymi różnią się dwa obrazy PNG.
Future<double> roznica(List<int> obraz, List<int> wzorzec) async {
  final wynik = await GoldenFileComparator.compareLists(obraz, wzorzec);
  wynik.dispose();
  return wynik.diffPercent;
}
