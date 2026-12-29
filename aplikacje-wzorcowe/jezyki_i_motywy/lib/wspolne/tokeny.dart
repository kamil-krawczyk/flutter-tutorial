import 'dart:ui' show lerpDouble;

import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

/// Cztery role jednego statusu, na wzór primary i primaryContainer
/// w ColorScheme: kolor z treścią na nim i kontener z treścią na nim.
typedef KolorStatusu = ({
  Color kolor,
  Color naKolorze,
  Color kontener,
  Color naKontenerze,
});

/// Kolory bazowe statusów, zanim dopasuje się je do koloru źródłowego.
/// Jedyne miejsce w aplikacji, w którym są zapisane.
const bazaSukcesu = Color(0xFF2E7D32);
const bazaOstrzezenia = Color(0xFFFFB300);
const bazaInformacji = Color(0xFF0277BD);

/// [baza] z odcieniem przesuniętym w stronę [zrodlo]: o połowę różnicy
/// odcieni, najwyżej o 15°. Ton zostaje ten sam.
Color zharmonizuj(Color baza, Color zrodlo) =>
    Color(Blend.harmonize(baza.toARGB32(), zrodlo.toARGB32()));

/// Role statusu z jego własnej palety tonalnej, tym samym algorytmem,
/// którym fromSeed liczy primary i primaryContainer, z tym samym
/// poziomem kontrastu co paleta aplikacji.
KolorStatusu kolorStatusu(
  Color baza,
  Color zrodlo,
  Brightness jasnosc, {
  double kontrast = 0,
}) {
  final paleta = ColorScheme.fromSeed(
    seedColor: zharmonizuj(baza, zrodlo),
    brightness: jasnosc,
    contrastLevel: kontrast,
  );
  return (
    kolor: paleta.primary,
    naKolorze: paleta.onPrimary,
    kontener: paleta.primaryContainer,
    naKontenerze: paleta.onPrimaryContainer,
  );
}

KolorStatusu _lerpStatusu(KolorStatusu a, KolorStatusu b, double t) => (
  kolor: Color.lerp(a.kolor, b.kolor, t)!,
  naKolorze: Color.lerp(a.naKolorze, b.naKolorze, t)!,
  kontener: Color.lerp(a.kontener, b.kontener, t)!,
  naKontenerze: Color.lerp(a.naKontenerze, b.naKontenerze, t)!,
);

/// Kolory semantyczne, których nie ma w ColorScheme.
class KoloryStatusow extends ThemeExtension<KoloryStatusow> {
  const KoloryStatusow({
    required this.sukces,
    required this.ostrzezenie,
    required this.informacja,
  });

  /// Statusy dopasowane do koloru źródłowego motywu, jego jasności
  /// i poziomu kontrastu.
  factory KoloryStatusow.zharmonizowane({
    required Color zrodlo,
    required Brightness jasnosc,
    double kontrast = 0,
  }) => KoloryStatusow(
    sukces: kolorStatusu(bazaSukcesu, zrodlo, jasnosc, kontrast: kontrast),
    ostrzezenie: kolorStatusu(
      bazaOstrzezenia,
      zrodlo,
      jasnosc,
      kontrast: kontrast,
    ),
    informacja: kolorStatusu(
      bazaInformacji,
      zrodlo,
      jasnosc,
      kontrast: kontrast,
    ),
  );

  final KolorStatusu sukces;
  final KolorStatusu ostrzezenie;
  final KolorStatusu informacja;

  @override
  KoloryStatusow copyWith({
    KolorStatusu? sukces,
    KolorStatusu? ostrzezenie,
    KolorStatusu? informacja,
  }) => KoloryStatusow(
    sukces: sukces ?? this.sukces,
    ostrzezenie: ostrzezenie ?? this.ostrzezenie,
    informacja: informacja ?? this.informacja,
  );

  @override
  KoloryStatusow lerp(KoloryStatusow? other, double t) {
    if (other == null) return this;
    return KoloryStatusow(
      sukces: _lerpStatusu(sukces, other.sukces, t),
      ostrzezenie: _lerpStatusu(ostrzezenie, other.ostrzezenie, t),
      informacja: _lerpStatusu(informacja, other.informacja, t),
    );
  }

  // ThemeData porównuje rozszerzenia przez == (moduł 2.3).
  @override
  bool operator ==(Object other) =>
      other is KoloryStatusow &&
      other.sukces == sukces &&
      other.ostrzezenie == ostrzezenie &&
      other.informacja == informacja;

  @override
  int get hashCode => Object.hash(sukces, ostrzezenie, informacja);
}

/// Odstępy i promienie zaokrągleń: te same w jasnym i ciemnym motywie.
class Wymiary extends ThemeExtension<Wymiary> {
  const Wymiary({
    required this.odstepMaly,
    required this.odstepSredni,
    required this.odstepDuzy,
    required this.promienMaly,
    required this.promienDuzy,
  });

  static const standardowe = Wymiary(
    odstepMaly: 4,
    odstepSredni: 8,
    odstepDuzy: 16,
    promienMaly: 8,
    promienDuzy: 16,
  );

  final double odstepMaly;
  final double odstepSredni;
  final double odstepDuzy;
  final double promienMaly;
  final double promienDuzy;

  @override
  Wymiary copyWith({
    double? odstepMaly,
    double? odstepSredni,
    double? odstepDuzy,
    double? promienMaly,
    double? promienDuzy,
  }) => Wymiary(
    odstepMaly: odstepMaly ?? this.odstepMaly,
    odstepSredni: odstepSredni ?? this.odstepSredni,
    odstepDuzy: odstepDuzy ?? this.odstepDuzy,
    promienMaly: promienMaly ?? this.promienMaly,
    promienDuzy: promienDuzy ?? this.promienDuzy,
  );

  @override
  Wymiary lerp(Wymiary? other, double t) {
    if (other == null) return this;
    return Wymiary(
      odstepMaly: lerpDouble(odstepMaly, other.odstepMaly, t)!,
      odstepSredni: lerpDouble(odstepSredni, other.odstepSredni, t)!,
      odstepDuzy: lerpDouble(odstepDuzy, other.odstepDuzy, t)!,
      promienMaly: lerpDouble(promienMaly, other.promienMaly, t)!,
      promienDuzy: lerpDouble(promienDuzy, other.promienDuzy, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Wymiary &&
      other.odstepMaly == odstepMaly &&
      other.odstepSredni == odstepSredni &&
      other.odstepDuzy == odstepDuzy &&
      other.promienMaly == promienMaly &&
      other.promienDuzy == promienDuzy;

  @override
  int get hashCode => Object.hash(
    odstepMaly,
    odstepSredni,
    odstepDuzy,
    promienMaly,
    promienDuzy,
  );
}

/// Skróty: context.statusy i context.wymiary zamiast
/// Theme.of(context).extension<…>()!.
extension TokenyMotywu on BuildContext {
  KoloryStatusow get statusy => Theme.of(this).extension<KoloryStatusow>()!;
  Wymiary get wymiary => Theme.of(this).extension<Wymiary>()!;
}
