import 'dart:io';
import 'dart:isolate';

import 'statystyki.dart';

/// Ćwiczenie 3 (moduł 3.2): statystyki pliku bez zamiany na String.
/// Odczyt i liczenie w osobnym isolate'cie; do C trafiają bajty z dysku.
Future<Statystyki> policzPlik(String sciezka) =>
    Isolate.run(() => policzBajty(File(sciezka).readAsBytesSync()));
