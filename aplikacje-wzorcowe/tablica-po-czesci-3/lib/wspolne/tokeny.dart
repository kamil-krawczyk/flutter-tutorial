import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

/// Kolor statusu z treścią na nim, na wzór primary i onPrimary.
typedef KolorStatusu = ({Color kolor, Color naKolorze});

/// Kolory bazowe statusów, zanim dopasuje się je do palety aplikacji.
const bazaSukcesu = Color(0xFF2E7D32);
const bazaOstrzezenia = Color(0xFFFFB300);

/// Status z własnej palety tonalnej: odcień bazy przesunięty w stronę
/// koloru źródłowego (Blend.harmonize), ton i kontrast jak w palecie.
KolorStatusu kolorStatusu(
  Color baza,
  Color zrodlo,
  Brightness jasnosc,
  double kontrast,
) {
  final paleta = ColorScheme.fromSeed(
    seedColor: Color(Blend.harmonize(baza.toARGB32(), zrodlo.toARGB32())),
    brightness: jasnosc,
    contrastLevel: kontrast,
  );
  return (kolor: paleta.primary, naKolorze: paleta.onPrimary);
}

/// Kolory semantyczne, których nie ma w ColorScheme: zmiany na serwerze
/// (sukces) i zmiany, które jeszcze tam nie dotarły (ostrzeżenie).
class KoloryStatusow extends ThemeExtension<KoloryStatusow> {
  const KoloryStatusow({required this.sukces, required this.ostrzezenie});

  factory KoloryStatusow.dla(
    Color zrodlo,
    Brightness jasnosc,
    double kontrast,
  ) => KoloryStatusow(
    sukces: kolorStatusu(bazaSukcesu, zrodlo, jasnosc, kontrast),
    ostrzezenie: kolorStatusu(bazaOstrzezenia, zrodlo, jasnosc, kontrast),
  );

  final KolorStatusu sukces;
  final KolorStatusu ostrzezenie;

  @override
  KoloryStatusow copyWith({KolorStatusu? sukces, KolorStatusu? ostrzezenie}) =>
      KoloryStatusow(
        sukces: sukces ?? this.sukces,
        ostrzezenie: ostrzezenie ?? this.ostrzezenie,
      );

  // Bez lerp zmiana motywu przeskoczyłaby w statusach od razu (moduł 2.3).
  @override
  KoloryStatusow lerp(KoloryStatusow? other, double t) {
    if (other == null) return this;
    KolorStatusu miedzy(KolorStatusu a, KolorStatusu b) => (
      kolor: Color.lerp(a.kolor, b.kolor, t)!,
      naKolorze: Color.lerp(a.naKolorze, b.naKolorze, t)!,
    );
    return KoloryStatusow(
      sukces: miedzy(sukces, other.sukces),
      ostrzezenie: miedzy(ostrzezenie, other.ostrzezenie),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KoloryStatusow &&
      other.sukces == sukces &&
      other.ostrzezenie == ostrzezenie;

  @override
  int get hashCode => Object.hash(sukces, ostrzezenie);
}

/// Skrót: context.statusy zamiast Theme.of(context).extension<…>()!.
extension TokenyMotywu on BuildContext {
  KoloryStatusow get statusy => Theme.of(this).extension<KoloryStatusow>()!;
}
