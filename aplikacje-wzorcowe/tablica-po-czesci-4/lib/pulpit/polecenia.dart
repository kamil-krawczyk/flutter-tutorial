import 'dart:ui' show AppExitType;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../dane/konfiguracja.dart';
import '../domena/model.dart';
import '../sesja/sesja.dart';
import '../ui/nawigacja/trasy.dart';
import '../ui/projekty/ekran_projektow.dart' show wyloguj;
import '../ui/projekty/projekty.dart';
import '../ui/zadania/szczegoly_zadania.dart' show DialogTytulu;
import '../ui/zadania/zadania_projektu.dart';
import '../wspolne/rama.dart';

part 'polecenia.g.dart';

/// Adres bieżącego ekranu. Menu i skróty stoją nad Navigatorem, więc
/// o ekranie dowiadują się od routera, a nie z drzewa widgetów.
@Riverpod(keepAlive: true)
class AdresEkranu extends _$AdresEkranu {
  @override
  Uri build() {
    final delegat = ref.watch(routerProvider).routerDelegate;
    // Router powiadamia też w trakcie budowania drzewa (np. przy pierwszej
    // trasie), a wtedy Riverpod nie pozwala zmieniać providerów. Nowy
    // adres zapisujemy więc zaraz po bieżącej pracy synchronicznej.
    void zmiana() => Future.microtask(() {
      if (ref.mounted) state = naWierzchu(delegat.currentConfiguration);
    });
    delegat.addListener(zmiana);
    ref.onDispose(() => delegat.removeListener(zmiana));
    return naWierzchu(delegat.currentConfiguration);
  }
}

/// Adres ekranu na wierzchu. Ekran dodany przez push (np. ustawienia) to
/// osobna lista dopasowań na końcu konfiguracji, z własnym adresem.
Uri naWierzchu(RouteMatchList konfiguracja) =>
    switch (konfiguracja.matches.lastOrNull) {
      ImperativeRouteMatch(:final matches) => matches.uri,
      _ => konfiguracja.uri,
    };

/// Projekt z adresu `/projekty/7…` albo null.
int? projektZAdresu(Uri adres) => switch (adres.pathSegments) {
  ['projekty', final id, ...] => int.tryParse(id),
  _ => null,
};

/// Otwarte zadanie z adresu `/projekty/7?zadanie=3` albo null.
int? zadanieZAdresu(Uri adres) => projektZAdresu(adres) == null
    ? null
    : int.tryParse(adres.queryParameters['zadanie'] ?? '');

/// Skrót z klawiszem Cmd na macOS i Ctrl na Linuksie (desktop 1.2).
SingleActivator skrot(LogicalKeyboardKey klawisz) {
  final mac = defaultTargetPlatform == TargetPlatform.macOS;
  return SingleActivator(klawisz, meta: mac, control: !mac);
}

/// Pozycja menu z opcjonalnym skrótem; [wykonaj] null wyłącza pozycję.
typedef Polecenie = ({
  String etykieta,
  SingleActivator? skrot,
  VoidCallback? wykonaj,
});

/// Menu aplikacji (na pasku menu macOS albo w oknie na Linuksie) i skróty
/// tych samych poleceń, działające w każdym ekranie.
class MenuTablicy extends ConsumerWidget {
  const MenuTablicy({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final router = ref.watch(routerProvider);
    final adres = ref.watch(adresEkranuProvider);
    final projekt = projektZAdresu(adres);
    final zalogowany = ref.watch(sesjaProvider).value is Zalogowany;
    final rola = projekt == null
        ? null
        : ref.watch(projektProvider(projekt)).value?.role;
    // Dialogi potrzebują kontekstu pod Navigatorem, a menu jest nad nim.
    BuildContext nawigator() =>
        router.routerDelegate.navigatorKey.currentContext!;

    final Polecenie nowe = (
      etykieta: l10n.zadaniaNowe,
      skrot: skrot(LogicalKeyboardKey.keyN),
      wykonaj: projekt != null && (rola?.includes(ProjectRole.editor) ?? false)
          ? () => noweZadanie(nawigator(), ref, projekt)
          : null,
    );
    final Polecenie synchronizuj = (
      etykieta: l10n.zadaniaSynchronizuj,
      skrot: skrot(LogicalKeyboardKey.keyR),
      wykonaj: projekt == null
          ? null
          : () => ref
                .read(synchronizacjaProvider(projekt).notifier)
                .synchronizuj(),
    );
    final Polecenie projekty = (
      etykieta: l10n.projektyTytul,
      skrot: null,
      wykonaj: zalogowany ? () => router.go('/projekty') : null,
    );
    final Polecenie ustawienia = (
      etykieta: l10n.ustawieniaTytul,
      skrot: skrot(LogicalKeyboardKey.comma),
      wykonaj: adres.path == '/ustawienia'
          ? null
          : () => router.push('/ustawienia'),
    );
    final Polecenie wylogujSie = (
      etykieta: l10n.projektyWyloguj,
      skrot: null,
      wykonaj: zalogowany ? () => wyloguj(nawigator(), ref) : null,
    );
    final Polecenie oProgramie = (
      etykieta: l10n.pulpitOProgramie(l10n.tytulAplikacji),
      skrot: null,
      wykonaj: () => showAboutDialog(
        context: nawigator(),
        applicationName: l10n.tytulAplikacji,
        applicationVersion: wersjaAplikacji,
      ),
    );
    final Polecenie zakoncz = (
      etykieta: l10n.pulpitZakoncz(l10n.tytulAplikacji),
      skrot: skrot(LogicalKeyboardKey.keyQ),
      wykonaj: () =>
          ServicesBinding.instance.exitApplication(AppExitType.cancelable),
    );
    final zadania = [nowe, synchronizuj, projekty];

    // Skróty z tej samej listy: na Linuksie skrót przy pozycji menu to
    // tylko napis, a na macOS Flutter dostaje klawisz przed menu (desktop 1.3).
    final skroty = {
      for (final p in [...zadania, ustawienia, zakoncz])
        if ((p.skrot, p.wykonaj) case (final skrot?, final wykonaj?))
          skrot: wykonaj,
    };
    return CallbackShortcuts(
      bindings: skroty,
      child: defaultTargetPlatform == TargetPlatform.macOS
          ? PlatformMenuBar(
              menus: [
                PlatformMenu(
                  label: l10n.tytulAplikacji,
                  menus: [
                    _natywne([oProgramie, ustawienia]),
                    const PlatformMenuItemGroup(
                      members: [
                        PlatformProvidedMenuItem(
                          type: PlatformProvidedMenuItemType.hide,
                        ),
                      ],
                    ),
                    _natywne([wylogujSie, zakoncz]),
                  ],
                ),
                PlatformMenu(
                  label: l10n.pulpitMenuZadania,
                  menus: [_natywne(zadania)],
                ),
                PlatformMenu(
                  label: l10n.pulpitMenuOkno,
                  menus: const [
                    PlatformProvidedMenuItem(
                      type: PlatformProvidedMenuItemType.minimizeWindow,
                    ),
                    PlatformProvidedMenuItem(
                      type: PlatformProvidedMenuItemType.zoomWindow,
                    ),
                    PlatformProvidedMenuItem(
                      type: PlatformProvidedMenuItemType.toggleFullScreen,
                    ),
                  ],
                ),
              ],
              child: child,
            )
          // MenuBar otwiera podmenu w Overlay, a nad Navigatorem go nie ma.
          : Overlay.wrap(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MenuBar(
                    children: [
                      SubmenuButton(
                        menuChildren: [
                          ..._wOknie([oProgramie, ustawienia]),
                          const Divider(),
                          ..._wOknie([wylogujSie, zakoncz]),
                        ],
                        child: Text(l10n.tytulAplikacji),
                      ),
                      SubmenuButton(
                        menuChildren: _wOknie(zadania),
                        child: Text(l10n.pulpitMenuZadania),
                      ),
                    ],
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
    );
  }

  static PlatformMenuItemGroup _natywne(List<Polecenie> polecenia) =>
      PlatformMenuItemGroup(
        members: [
          for (final p in polecenia)
            PlatformMenuItem(
              label: p.etykieta,
              shortcut: p.skrot,
              onSelected: p.wykonaj,
            ),
        ],
      );

  static List<Widget> _wOknie(List<Polecenie> polecenia) => [
    for (final p in polecenia)
      MenuItemButton(
        shortcut: p.skrot,
        onPressed: p.wykonaj,
        child: Text(p.etykieta),
      ),
  ];
}

/// Dialog nowego zadania w projekcie [projektId]: ten sam co przy zmianie
/// tytułu, z innym nagłówkiem i przyciskiem.
Future<void> noweZadanie(BuildContext context, WidgetRef ref, int projektId) =>
    showDialog<void>(
      context: context,
      builder: (context) => DialogTytulu(
        tytul: '',
        naglowek: context.l10n.zadaniaNowe,
        przycisk: context.l10n.zadaniaDodaj,
        zapisz: (tytul) =>
            ref.read(zadaniaProjektuProvider(projektId).notifier).dodaj(tytul),
      ),
    );
