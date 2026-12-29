import 'package:material_ui/material_ui.dart';

import '../m2_1/motyw_ze_schematu.dart';
import '../wspolne/tokeny.dart';

/// Motyw podglądu z modułu 2.1 razem z tokenami: statusy dopasowane
/// do koloru [zrodlo] i jasności palety [schemat].
ThemeData motywZTokenami(ColorScheme schemat, Color zrodlo) =>
    motywZeSchematu(schemat).copyWith(
      extensions: [
        KoloryStatusow.zharmonizowane(
          zrodlo: zrodlo,
          jasnosc: schemat.brightness,
        ),
        Wymiary.standardowe,
      ],
    );
