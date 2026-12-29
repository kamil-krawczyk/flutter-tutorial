import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';

/// Kierunek akapitu dla tekstu wpisanego przez użytkownika: według słów
/// tekstu, a nie według języka aplikacji. Tekst bez liter i cyfr: [domyslny].
TextDirection kierunekWpisu(String tekst, TextDirection domyslny) {
  if (tekst.trim().isEmpty) return domyslny;
  return switch (intl.Bidi.estimateDirectionOfText(tekst)) {
    intl.TextDirection.RTL => TextDirection.rtl,
    intl.TextDirection.LTR => TextDirection.ltr,
    _ => domyslny,
  };
}
