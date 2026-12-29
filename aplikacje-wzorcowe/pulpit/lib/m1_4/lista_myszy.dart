import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/notatnik.dart';
import '../wspolne/aplikacja.dart';
import 'informacje.dart';

/// Lista notatek, które zawierają szukany tekst, z obsługą myszy.
class ListaMyszy extends ConsumerWidget {
  const ListaMyszy({super.key, required this.filtr});

  final String filtr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stan = ref.watch(notatnikProvider);
    final szukany = filtr.toLowerCase();
    return ListView(
      children: [
        for (final (i, notatka) in stan.notatki.indexed)
          if (notatka.tekst.toLowerCase().contains(szukany))
            PozycjaNotatki(
              indeks: i,
              notatka: notatka,
              wybrana: i == stan.wybrana,
            ),
      ],
    );
  }
}

/// Pozycja listy: najechanie myszą pokazuje przycisk zamknięcia, prawy
/// przycisk (na macOS także Ctrl+klik) otwiera menu kontekstowe.
class PozycjaNotatki extends ConsumerStatefulWidget {
  const PozycjaNotatki({
    super.key,
    required this.indeks,
    required this.notatka,
    required this.wybrana,
  });

  final int indeks;
  final Notatka notatka;
  final bool wybrana;

  @override
  ConsumerState<PozycjaNotatki> createState() => _PozycjaNotatkiState();
}

class _PozycjaNotatkiState extends ConsumerState<PozycjaNotatki> {
  final _menu = MenuController();
  var _najechana = false;
  var _wcisniecie = Offset.zero;

  void _wybierz() => ref.read(notatnikProvider.notifier).wybierz(widget.indeks);

  void _otworzMenu(Offset miejsce) {
    _wybierz();
    _menu.open(position: miejsce);
  }

  void _klik() {
    // macOS: Ctrl+klik to lewy przycisk z wciśniętym Ctrl, nie prawy.
    if (defaultTargetPlatform == TargetPlatform.macOS &&
        HardwareKeyboard.instance.isControlPressed) {
      _otworzMenu(_wcisniecie);
    } else {
      _wybierz();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final notatnik = ref.read(notatnikProvider.notifier);
    final notatka = widget.notatka;
    return MenuAnchor(
      controller: _menu,
      menuChildren: [
        MenuItemButton(
          onPressed: notatka.niezapisana ? notatnik.zapisz : null,
          child: Text(l10n.menuZapisz),
        ),
        MenuItemButton(
          onPressed: () => pokazInformacje(context, notatka),
          child: Text(l10n.myszInformacje),
        ),
        const Divider(),
        MenuItemButton(
          onPressed: notatnik.zamknij,
          child: Text(l10n.menuZamknijNotatke),
        ),
      ],
      child: MouseRegion(
        onEnter: (_) => setState(() => _najechana = true),
        onExit: (_) => setState(() => _najechana = false),
        child: Listener(
          // Listener nie bierze udziału w rozstrzyganiu gestów: widzi każde
          // wciśnięcie, także to, które potem wygra ListTile.
          onPointerDown: (zdarzenie) => _wcisniecie = zdarzenie.localPosition,
          child: GestureDetector(
            onSecondaryTapUp: (szczegoly) =>
                _otworzMenu(szczegoly.localPosition),
            child: ListTile(
              title: Text(notatka.nazwa ?? l10n.menuBezNazwy(notatka.numer)),
              trailing: _najechana
                  ? IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: l10n.menuZamknijNotatke,
                      onPressed: () {
                        _wybierz();
                        notatnik.zamknij();
                      },
                    )
                  : notatka.niezapisana
                  ? const Icon(Icons.circle, size: 10)
                  : null,
              selected: widget.wybrana,
              onTap: _klik,
              onFocusChange: (fokus) {
                if (fokus) _wybierz();
              },
            ),
          ),
        ),
      ),
    );
  }
}
