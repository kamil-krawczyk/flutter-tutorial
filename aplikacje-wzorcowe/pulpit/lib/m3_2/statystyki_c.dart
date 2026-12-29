/// Wiązania do src/statystyki.h, pisane ręcznie (struktura i funkcja).
/// Biblioteka to zasób kodu z hook/build.dart: package:pulpit/statystyki.
@DefaultAsset('package:pulpit/statystyki')
library;

import 'dart:ffi';

/// Struktura Statystyki z C: te same pola, w tej samej kolejności.
final class StatystykiC extends Struct {
  @Int64()
  external int slowa;

  @Int64()
  external int linie;
}

/// Statystyki statystyki_policz(const uint8_t* tekst, size_t dlugosc);
@Native<StatystykiC Function(Pointer<Uint8>, Size)>(symbol: 'statystyki_policz')
external StatystykiC statystykiPolicz(Pointer<Uint8> tekst, int dlugosc);
