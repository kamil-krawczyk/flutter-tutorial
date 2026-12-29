import 'dart:ui' show AppExitType;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart'
    show Window, WindowCloseRequestedEvent;

import '../l10n/app_localizations.dart';
import '../m1_1/okno.dart' show oknoProvider;
import '../m1_2/notatnik.dart';
import '../wspolne/aplikacja.dart';
import 'ikona_zasobnika.dart';

/// Menu ikony: polecenia, które mają sens także przy schowanym oknie.
List<PozycjaMenu?> menuZasobnika(
  AppLocalizations l10n, {
  required VoidCallback pokaz,
  required VoidCallback nowa,
  required VoidCallback zakoncz,
}) => [
  (etykieta: l10n.zasobnikPokaz, wybierz: pokaz),
  (etykieta: l10n.menuNowa, wybierz: nowa),
  null,
  (etykieta: l10n.menuZakoncz(l10n.tytulAplikacji), wybierz: zakoncz),
];

/// Zamknięcie okna (przycisk na ramce, Alt+F4) chowa je do zasobnika.
/// Zakończenie aplikacji (Cmd+Q, menu, wylogowanie) działa jak dotąd.
void chowajPrzyZamknieciu(Window okno) {
  okno.addListener((zdarzenie) {
    if (zdarzenie is WindowCloseRequestedEvent) {
      zdarzenie.request.cancel();
      okno.hide();
    }
  });
}

/// Trzyma ikonę w zasobniku w zgodzie z językiem i stanem notatnika.
class Zasobnik extends ConsumerStatefulWidget {
  const Zasobnik({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<Zasobnik> createState() => _ZasobnikState();
}

class _ZasobnikState extends ConsumerState<Zasobnik> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(notatnikProvider, (_, _) => _odswiez());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _odswiez(); // pierwszy raz i po każdej zmianie języka
  }

  void _odswiez() {
    final ikona = ref.read(ikonaZasobnikaProvider);
    if (ikona == null) return;
    final l10n = context.l10n;
    final notatki = ref.read(notatnikProvider).notatki;
    final niezapisane = notatki.where((n) => n.niezapisana).length;
    ikona.ustaw(
      podpowiedz: l10n.zasobnikPodpowiedz(l10n.tytulAplikacji, niezapisane),
      menu: menuZasobnika(
        l10n,
        pokaz: _pokaz,
        nowa: () {
          ref.read(notatnikProvider.notifier).nowa();
          _pokaz();
        },
        zakoncz: () =>
            ServicesBinding.instance.exitApplication(AppExitType.cancelable),
      ),
    );
  }

  void _pokaz() => ref.read(oknoProvider)?.show();

  @override
  Widget build(BuildContext context) => widget.child;
}
