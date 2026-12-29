import 'package:material_ui/material_ui.dart';

import '../m1_4/jezyk.dart';
import 'adres.dart';

/// Język dla adresu bez języka: zapisany wybór użytkownika (moduł 1.4),
/// a gdy go nie ma albo to „jak w systemie”, język przeglądarki.
String jezykStartowy(String? zapisany, List<Locale> przegladarka) {
  if (zapisany != null &&
      zapisany != jakWSystemie &&
      kodyJezykow.contains(zapisany)) {
    return zapisany;
  }
  return jezykDomyslny(przegladarka);
}
