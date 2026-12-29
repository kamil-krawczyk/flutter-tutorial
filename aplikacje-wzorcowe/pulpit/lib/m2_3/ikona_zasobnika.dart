import 'package:flutter/foundation.dart' show VoidCallback, listEquals;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:tray_manager/tray_manager.dart'
    show
        ContextMenuTrigger,
        ImageAsset,
        Menu,
        MenuItem,
        MenuItemClickedEvent,
        MenuItemType,
        TrayIcon,
        TrayIconDoubleClickedEvent,
        TrayManager;

import '../m1_1/okno.dart' show oknoProvider;

part 'ikona_zasobnika.g.dart';

/// Pozycja menu ikony w zasobniku.
typedef PozycjaMenu = ({String etykieta, VoidCallback wybierz});

/// Ikona w zasobniku widziana z Darta: podpowiedź i menu (null to kreska).
abstract interface class IkonaZasobnika {
  void ustaw({required String podpowiedz, required List<PozycjaMenu?> menu});
}

/// Ikona aplikacji w zasobniku albo null, gdy system jej nie obsługuje
/// (Linux bez sesyjnej szyny D-Bus). Testy podstawiają atrapę.
@Riverpod(keepAlive: true)
IkonaZasobnika? ikonaZasobnika(Ref ref) {
  if (!TrayManager.instance.isSupported()) return null;
  final ikona = TrayIcon.create();
  if (ikona == null) return null;
  ikona
    ..icon = ImageAsset.fromAsset('assets/zasobnik/ikona.png')
    // Szablon: kolor ikony dobiera macOS do paska, a na Linuksie pakiet
    // do motywu GTK albo ustawień jasny/ciemny.
    ..isIconTemplate = true
    // Kliknięcie ikony otwiera menu (na Linuksie robi to panel).
    ..setContextMenuTrigger(ContextMenuTrigger.clicked)
    ..setVisible(true);
  // Bez słuchacza macOS nie obsługuje kliknięć ikony. Podwójne kliknięcie
  // (na GNOME: aktywacja ikony) pokazuje okno.
  ikona.addListener((zdarzenie) {
    if (zdarzenie is TrayIconDoubleClickedEvent) {
      ref.read(oknoProvider)?.show();
    }
  });
  ref.onDispose(ikona.dispose);
  return _IkonaNatywna(ikona);
}

class _IkonaNatywna implements IkonaZasobnika {
  _IkonaNatywna(this._ikona);

  final TrayIcon _ikona;

  List<String?> _etykiety = const [];

  @override
  void ustaw({required String podpowiedz, required List<PozycjaMenu?> menu}) {
    _ikona.setTooltip(podpowiedz);
    final etykiety = [for (final pozycja in menu) pozycja?.etykieta];
    if (listEquals(etykiety, _etykiety)) return; // menu bez zmian
    final nowe = Menu.create()!;
    for (final pozycja in menu) {
      if (pozycja == null) {
        nowe.addSeparator();
        continue;
      }
      final element = MenuItem.createWithLabelAndType(
        pozycja.etykieta,
        MenuItemType.normal,
      )!;
      element.addListener((zdarzenie) {
        if (zdarzenie is MenuItemClickedEvent) pozycja.wybierz();
      });
      nowe.addItem(element);
    }
    _ikona.setContextMenu(nowe);
    _etykiety = etykiety;
  }
}
