import 'dart:ui' show SystemColor;

import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_4/preferencje.dart';
import '../m2_1/anatomia.dart' show szesnastkowo;
import '../wspolne/motyw.dart';
import 'paleta.dart';

part 'wybrany_akcent.g.dart';

/// Ustawienia palety. Kolor null oznacza „kolor akcentu systemu”.
typedef Akcent = ({
  Color? kolor,
  DynamicSchemeVariant wariant,
  double kontrast,
});

/// Warianty i poziomy kontrastu, które użytkownik może wybrać.
const wariantyAkcentu = [
  DynamicSchemeVariant.tonalSpot,
  DynamicSchemeVariant.vibrant,
  DynamicSchemeVariant.fidelity,
];
const poziomyKontrastu = [0.0, 0.5, 1.0];

/// Zapisana wartość „kolor systemu”.
const kolorSystemuZapis = 'system';

/// Kolor, wariant i kontrast palety wybrane przez użytkownika.
@Riverpod(keepAlive: true)
class WybranyAkcent extends _$WybranyAkcent {
  static const kluczKoloru = 'akcent.kolor';
  static const kluczWariantu = 'akcent.wariant';
  static const kluczKontrastu = 'akcent.kontrast';
  static const klucze = {kluczKoloru, kluczWariantu, kluczKontrastu};

  @override
  Akcent build() {
    final zapis = ref.watch(preferencjeProvider);
    final kolor = zapis.getString(kluczKoloru);
    final wariant = DynamicSchemeVariant.values
        .asNameMap()[zapis.getString(kluczWariantu)];
    final kontrast = zapis.getDouble(kluczKontrastu);
    // Wartość, której ta wersja nie zna, daje wartość początkową.
    return (
      kolor: kolor == kolorSystemuZapis
          ? null
          : kolorZTekstu(kolor ?? '') ?? kolorZrodlowy,
      wariant: wariantyAkcentu.contains(wariant)
          ? wariant!
          : DynamicSchemeVariant.tonalSpot,
      kontrast: poziomyKontrastu.contains(kontrast) ? kontrast! : 0,
    );
  }

  Future<void> ustawKolor(Color? kolor) async {
    state = (kolor: kolor, wariant: state.wariant, kontrast: state.kontrast);
    await ref
        .read(preferencjeProvider)
        .setString(
          kluczKoloru,
          kolor == null ? kolorSystemuZapis : szesnastkowo(kolor),
        );
  }

  Future<void> ustawWariant(DynamicSchemeVariant wariant) async {
    state = (kolor: state.kolor, wariant: wariant, kontrast: state.kontrast);
    await ref.read(preferencjeProvider).setString(kluczWariantu, wariant.name);
  }

  Future<void> ustawKontrast(double kontrast) async {
    state = (kolor: state.kolor, wariant: state.wariant, kontrast: kontrast);
    await ref.read(preferencjeProvider).setDouble(kluczKontrastu, kontrast);
  }
}

/// Kolor akcentu systemu albo null, gdy platforma go nie udostępnia.
/// We Flutterze 3.50 udostępnia go tylko web (systemowy kolor CSS
/// AccentColor), odczytany raz, przy pierwszym użyciu.
@Riverpod(keepAlive: true)
Color? kolorSystemu(Ref ref) {
  if (!SystemColor.platformProvidesSystemColors) return null;
  return SystemColor.light.accentColor.value;
}

/// Kolor źródłowy palety: wybrany, systemowy albo kolor projektu.
@riverpod
Color zrodloAkcentu(Ref ref) =>
    ref.watch(wybranyAkcentProvider).kolor ??
    ref.watch(kolorSystemuProvider) ??
    kolorZrodlowy;
