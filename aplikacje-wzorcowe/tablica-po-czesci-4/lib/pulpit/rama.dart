import 'dart:ui' show AppExitType;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/rama.dart';
import 'okno.dart';
import 'polecenia.dart';
import 'upuszczanie.dart';
import 'zasobnik.dart';

/// Rama desktopowa dla `MaterialApp.router(builder:)`: menu, skróty,
/// upuszczanie plików, tytuł okna i ikona w zasobniku.
Widget ramaPulpitu(BuildContext context, Widget? child) => RamaPulpitu(
  child: MenuTablicy(child: UpuszczanieZalacznikow(child: child!)),
);

/// Menu ikony: polecenia, które mają sens także przy schowanym oknie.
List<PozycjaMenu?> menuZasobnika(
  AppLocalizations l10n, {
  required VoidCallback pokaz,
  required VoidCallback zakoncz,
}) => [
  (etykieta: l10n.pulpitPokaz, wybierz: pokaz),
  null,
  (etykieta: l10n.pulpitZakoncz(l10n.tytulAplikacji), wybierz: zakoncz),
];

/// Trzyma tytuł okna i ikonę w zasobniku w zgodzie z językiem aplikacji
/// i liczbą zadań na dziś.
class RamaPulpitu extends ConsumerStatefulWidget {
  const RamaPulpitu({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<RamaPulpitu> createState() => _RamaPulpituState();
}

class _RamaPulpituState extends ConsumerState<RamaPulpitu> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(zadaniaNaDzisProvider, (_, _) => _odswiez());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _odswiez(); // pierwszy raz i po każdej zmianie języka
  }

  void _odswiez() {
    final l10n = context.l10n;
    ref.read(oknoProvider)?.title = l10n.tytulAplikacji;
    final ikona = ref.read(ikonaZasobnikaProvider);
    if (ikona == null) return;
    final ile = ref.read(zadaniaNaDzisProvider).value ?? 0;
    ikona.ustaw(
      // Liczba obok ikony; przy zerze sama ikona.
      napis: ile == 0
          ? ''
          : NumberFormat.decimalPattern(l10n.localeName).format(ile),
      podpowiedz: l10n.pulpitNaDzis(l10n.tytulAplikacji, ile),
      menu: menuZasobnika(
        l10n,
        pokaz: () => ref.read(oknoProvider)?.show(),
        zakoncz: () =>
            ServicesBinding.instance.exitApplication(AppExitType.cancelable),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
