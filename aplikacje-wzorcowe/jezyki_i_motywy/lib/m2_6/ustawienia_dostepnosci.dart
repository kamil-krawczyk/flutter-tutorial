import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_4/preferencje.dart';

part 'ustawienia_dostepnosci.g.dart';

/// Wygląd wybrany w aplikacji. Skala tekstu null: jak w systemie.
typedef Dostepnosc = ({
  double? skalaTekstu,
  bool wysokiKontrast,
  bool pogrubienie,
});

/// Skale tekstu do wyboru; null to „jak w systemie”.
const skaleTekstu = [null, 1.0, 1.5, 2.0];

/// Rozmiar tekstu, kontrast i pogrubienie ustawione w aplikacji.
@Riverpod(keepAlive: true)
class UstawieniaDostepnosci extends _$UstawieniaDostepnosci {
  static const kluczSkali = 'dostepnosc.skalaTekstu';
  static const kluczKontrastu = 'dostepnosc.wysokiKontrast';
  static const kluczPogrubienia = 'dostepnosc.pogrubienie';
  static const klucze = {kluczSkali, kluczKontrastu, kluczPogrubienia};

  @override
  Dostepnosc build() {
    final zapis = ref.watch(preferencjeProvider);
    final skala = zapis.getDouble(kluczSkali);
    return (
      // Skala spoza listy (np. z innej wersji aplikacji): jak w systemie.
      skalaTekstu: skaleTekstu.contains(skala) ? skala : null,
      wysokiKontrast: zapis.getBool(kluczKontrastu) ?? false,
      pogrubienie: zapis.getBool(kluczPogrubienia) ?? false,
    );
  }

  Future<void> ustawSkale(double? skala) async {
    state = (
      skalaTekstu: skala,
      wysokiKontrast: state.wysokiKontrast,
      pogrubienie: state.pogrubienie,
    );
    final zapis = ref.read(preferencjeProvider);
    if (skala == null) {
      await zapis.remove(kluczSkali);
    } else {
      await zapis.setDouble(kluczSkali, skala);
    }
  }

  Future<void> ustawKontrast(bool wlaczony) async {
    state = (
      skalaTekstu: state.skalaTekstu,
      wysokiKontrast: wlaczony,
      pogrubienie: state.pogrubienie,
    );
    await ref.read(preferencjeProvider).setBool(kluczKontrastu, wlaczony);
  }

  Future<void> ustawPogrubienie(bool wlaczone) async {
    state = (
      skalaTekstu: state.skalaTekstu,
      wysokiKontrast: state.wysokiKontrast,
      pogrubienie: wlaczone,
    );
    await ref.read(preferencjeProvider).setBool(kluczPogrubienia, wlaczone);
  }
}

/// Dane z systemu uzupełnione o wybór w aplikacji. Aplikacja może tylko
/// dołożyć: wysoki kontrast i pogrubienie, o które prosi system, zostają.
MediaQueryData zUstawieniami(MediaQueryData system, Dostepnosc wybor) =>
    system.copyWith(
      textScaler: switch (wybor.skalaTekstu) {
        null => system.textScaler,
        final skala => TextScaler.linear(skala),
      },
      highContrast: system.highContrast || wybor.wysokiKontrast,
      boldText: system.boldText || wybor.pogrubienie,
    );
