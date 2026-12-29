import 'package:material_ui/material_ui.dart';

import 'tokeny.dart';

/// Kolor źródłowy: Material 3 wylicza z niego całą paletę barw.
const kolorZrodlowy = Color(0xFF3F6FB5);

/// Motyw z koloru źródłowego. Bez parametrów nazwanych: kolor projektu,
/// zwykły kontrast, kształty i gęstość domyślne.
ThemeData motyw(
  Brightness jasnosc, {
  Color zrodlo = kolorZrodlowy,
  DynamicSchemeVariant wariant = DynamicSchemeVariant.tonalSpot,
  double kontrast = 0,
  double? promien,
  bool wiekszeKontrolki = false,
}) {
  final schemat = ColorScheme.fromSeed(
    seedColor: zrodlo,
    brightness: jasnosc,
    dynamicSchemeVariant: wariant,
    contrastLevel: kontrast,
  );
  final ksztalt = promien == null
      ? null
      : RoundedRectangleBorder(borderRadius: BorderRadius.circular(promien));
  final ksztaltPrzycisku = ksztalt == null
      ? null
      : WidgetStatePropertyAll(ksztalt);
  // Fokus z klawiatury: obrys 2 px na zewnątrz przycisku (moduł 2.6),
  // razem z kształtem skórki. Poza fokusem ramka domyślna.
  final przycisk = ButtonStyle(
    shape: ksztaltPrzycisku,
    side: WidgetStateProperty.resolveWith(
      (stany) => stany.contains(WidgetState.focused)
          ? BorderSide(
              color: schemat.onSurface,
              width: 2,
              strokeAlign: BorderSide.strokeAlignOutside,
            )
          : null,
    ),
  );
  return ThemeData(
    colorScheme: schemat,
    // null: gęstość i cele kliknięcia domyślne dla platformy (na
    // desktopie kompaktowe), inaczej jak na ekranie dotykowym.
    visualDensity: wiekszeKontrolki ? VisualDensity.standard : null,
    materialTapTargetSize: wiekszeKontrolki
        ? MaterialTapTargetSize.padded
        : null,
    // Tło wybranego wiersza z rodziny powierzchni: przy wysokim kontraście
    // kontenery ciemnieją, a CheckboxListTile pisze w nim kolorem secondary.
    listTileTheme: ListTileThemeData(
      selectedTileColor: schemat.surfaceContainerHighest,
    ),
    cardTheme: CardThemeData(shape: ksztalt),
    dialogTheme: DialogThemeData(shape: ksztalt),
    filledButtonTheme: FilledButtonThemeData(style: przycisk),
    outlinedButtonTheme: OutlinedButtonThemeData(style: przycisk),
    textButtonTheme: TextButtonThemeData(style: przycisk),
    iconButtonTheme: IconButtonThemeData(style: przycisk),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(shape: ksztaltPrzycisku),
    ),
    extensions: [KoloryStatusow.dla(zrodlo, jasnosc, kontrast)],
  );
}
