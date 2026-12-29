import 'dart:async';

import 'package:flutter/foundation.dart' show VoidCallback, listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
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
import 'package:window_manager/window_manager.dart'
    show Window, WindowCloseRequestedEvent;

import '../dane/baza.dart';
import '../sesja/sesja.dart';
import 'okno.dart';

part 'zasobnik.g.dart';

/// Ile niezrobionych zadań ma termin dziś albo wcześniej, we wszystkich
/// projektach zalogowanego użytkownika, które są w lokalnej kopii.
/// O północy provider liczy od nowa, bo zmienia się „dziś”.
@riverpod
Stream<int> zadaniaNaDzis(Ref ref) {
  final email = ref.watch(
    sesjaProvider.select(
      (sesja) => switch (sesja.value) {
        Zalogowany(:final email) => email,
        _ => null,
      },
    ),
  );
  if (email == null) return Stream.value(0);
  final teraz = DateTime.now();
  final polnoc = DateTime(teraz.year, teraz.month, teraz.day + 1);
  final minutnik = Timer(polnoc.difference(teraz), ref.invalidateSelf);
  ref.onDispose(minutnik.cancel);
  // Termin to dzień zapisany jako północ UTC (szczegoly_zadania.dart).
  final dzis = DateTime.utc(teraz.year, teraz.month, teraz.day);
  return ref.watch(bazaProvider).obserwujDoZrobienia(email, dzis);
}

/// Pozycja menu ikony w zasobniku.
typedef PozycjaMenu = ({String etykieta, VoidCallback wybierz});

/// Ikona w zasobniku widziana z Darta: napis obok ikony (macOS i panele
/// z AppIndicator), podpowiedź i menu (null to kreska).
abstract interface class IkonaZasobnika {
  void ustaw({
    required String napis,
    required String podpowiedz,
    required List<PozycjaMenu?> menu,
  });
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
    ..isIconTemplate = true
    ..setContextMenuTrigger(ContextMenuTrigger.clicked)
    ..setVisible(true);
  // Bez słuchacza macOS nie obsługuje kliknięć ikony (desktop 2.3).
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
  void ustaw({
    required String napis,
    required String podpowiedz,
    required List<PozycjaMenu?> menu,
  }) {
    _ikona
      ..setTitle(napis)
      ..setTooltip(podpowiedz);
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

/// Zamknięcie okna (przycisk na ramce, Alt+F4) chowa je do zasobnika.
/// Zakończenie aplikacji (Cmd+Q, menu, zasobnik) działa jak dotąd.
void chowajPrzyZamknieciu(Window okno) {
  okno.addListener((zdarzenie) {
    if (zdarzenie is WindowCloseRequestedEvent) {
      zdarzenie.request.cancel();
      okno.hide();
    }
  });
}
