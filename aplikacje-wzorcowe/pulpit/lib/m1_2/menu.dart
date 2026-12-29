import 'dart:ui' show AppExitType;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';
import 'notatnik.dart';
import 'ustawienia.dart';

/// Skrót z klawiszem Cmd na macOS i Ctrl na pozostałych systemach.
SingleActivator skrot(LogicalKeyboardKey klawisz, {bool shift = false}) {
  final mac = defaultTargetPlatform == TargetPlatform.macOS;
  return SingleActivator(klawisz, meta: mac, control: !mac, shift: shift);
}

/// Czy menu ma trafić na pasek menu systemu. Flutter ma do tego obsługę
/// tylko na macOS; --dart-define=MENU_W_OKNIE=true wymusza menu w oknie.
bool menuNatywne() =>
    defaultTargetPlatform == TargetPlatform.macOS &&
    !const bool.fromEnvironment('MENU_W_OKNIE');

/// Wersja do okna „O programie”, np. „1.0.0 (7)”: nazwa i numer wersji
/// z pubspec.yaml albo z --build-name i --build-number (moduł 4.1).
String? wersjaAplikacji() => switch ((appBuildName, appBuildNumber)) {
  (final String nazwa, final String numer) => '$nazwa ($numer)',
  (final String nazwa, null) => nazwa,
  _ => null,
};

/// Polecenia plików (moduł 2.1): Otwórz…, Otwórz ostatnie, Zapisz jako…
/// i „Zapisz” do pliku zamiast zapisu w pamięci.
typedef PoleceniaPlikow = ({
  VoidCallback otworz,
  List<({String nazwa, VoidCallback otworz})> ostatnie,
  VoidCallback zapisz,
  VoidCallback zapiszJako,
});

/// Menu notatnika: na pasku menu macOS albo jako pasek w oknie.
class MenuNotatnika extends ConsumerWidget {
  const MenuNotatnika({
    super.key,
    this.szukaj,
    this.pliki,
    required this.child,
  });

  final Widget child;

  /// Edycja > Znajdź (moduł 1.3); bez tego polecenia menu Edycja nie ma.
  final VoidCallback? szukaj;

  /// Polecenia plików (moduł 2.1); bez nich menu Plik ma tylko Nowa,
  /// Zapisz i Zamknij.
  final PoleceniaPlikow? pliki;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final stan = ref.watch(notatnikProvider);
    final notatnik = ref.read(notatnikProvider.notifier);
    final pokazListe = ref.watch(pokazListeProvider);
    final jezyk = Localizations.localeOf(context).languageCode;

    // Wspólne dla obu wersji menu: null wyłącza pozycję.
    final zapisz = stan.biezaca?.niezapisana ?? false
        ? pliki?.zapisz ?? notatnik.zapisz
        : null;
    final zapiszJako = stan.biezaca == null ? null : pliki?.zapiszJako;
    final zamknij = stan.biezaca == null ? null : notatnik.zamknij;
    void przelaczListe() =>
        ref.read(pokazListeProvider.notifier).ustaw(!pokazListe);
    void zakoncz() =>
        ServicesBinding.instance.exitApplication(AppExitType.cancelable);
    final jezyki = [
      for (final locale in AppLocalizations.supportedLocales)
        (
          kod: locale.languageCode,
          nazwa: lookupAppLocalizations(locale).menuNazwaJezyka,
        ),
    ];
    void ustawJezyk(String kod) =>
        ref.read(jezykAplikacjiProvider.notifier).ustaw(Locale(kod));

    if (menuNatywne()) {
      return PlatformMenuBar(
        menus: [
          PlatformMenu(
            label: l10n.tytulAplikacji,
            menus: [
              PlatformMenuItem(
                label: l10n.menuOProgramie(l10n.tytulAplikacji),
                onSelected: () => showAboutDialog(
                  context: context,
                  applicationName: l10n.tytulAplikacji,
                  applicationVersion: wersjaAplikacji(),
                ),
              ),
              const PlatformMenuItemGroup(
                members: [
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.servicesSubmenu,
                  ),
                ],
              ),
              const PlatformMenuItemGroup(
                members: [
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.hide,
                  ),
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.hideOtherApplications,
                  ),
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.showAllApplications,
                  ),
                ],
              ),
              PlatformMenuItemGroup(
                members: [
                  PlatformMenuItem(
                    label: l10n.menuZakoncz(l10n.tytulAplikacji),
                    shortcut: skrot(LogicalKeyboardKey.keyQ),
                    onSelected: zakoncz,
                  ),
                ],
              ),
            ],
          ),
          PlatformMenu(
            label: l10n.menuPlik,
            menus: [
              PlatformMenuItem(
                label: l10n.menuNowa,
                shortcut: skrot(LogicalKeyboardKey.keyN),
                onSelected: notatnik.nowa,
              ),
              if (pliki case final pliki?) ...[
                PlatformMenuItem(
                  label: l10n.plikiOtworz,
                  shortcut: skrot(LogicalKeyboardKey.keyO),
                  onSelected: pliki.otworz,
                ),
                PlatformMenu(
                  label: l10n.plikiOstatnie,
                  menus: [
                    for (final plik in pliki.ostatnie)
                      PlatformMenuItem(
                        label: plik.nazwa,
                        onSelected: plik.otworz,
                      ),
                    if (pliki.ostatnie.isEmpty)
                      PlatformMenuItem(label: l10n.plikiBrakOstatnich),
                  ],
                ),
              ],
              PlatformMenuItem(
                label: l10n.menuZapisz,
                shortcut: skrot(LogicalKeyboardKey.keyS),
                onSelected: zapisz,
              ),
              if (pliki != null)
                PlatformMenuItem(
                  label: l10n.plikiZapiszJako,
                  shortcut: skrot(LogicalKeyboardKey.keyS, shift: true),
                  onSelected: zapiszJako,
                ),
              PlatformMenuItem(
                label: l10n.menuZamknijNotatke,
                shortcut: skrot(LogicalKeyboardKey.keyW),
                onSelected: zamknij,
              ),
            ],
          ),
          if (szukaj case final szukaj?)
            PlatformMenu(
              label: l10n.skrotyEdycja,
              menus: [
                PlatformMenuItem(
                  label: l10n.skrotyZnajdz,
                  shortcut: skrot(LogicalKeyboardKey.keyF),
                  onSelected: szukaj,
                ),
              ],
            ),
          PlatformMenu(
            label: l10n.menuWidok,
            menus: [
              PlatformMenuItem(
                // Kanał menu nie przenosi zaznaczenia: stan w etykiecie.
                label: pokazListe ? l10n.menuUkryjListe : l10n.menuPokazListe,
                onSelected: przelaczListe,
              ),
              PlatformMenuItemGroup(
                members: [
                  for (final (:kod, :nazwa) in jezyki)
                    PlatformMenuItem(
                      label: nazwa,
                      // Wybrany język: pozycja wyłączona.
                      onSelected: kod == jezyk ? null : () => ustawJezyk(kod),
                    ),
                ],
              ),
              const PlatformMenuItemGroup(
                members: [
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.toggleFullScreen,
                  ),
                ],
              ),
            ],
          ),
          PlatformMenu(
            label: l10n.menuOkno,
            menus: const [
              PlatformProvidedMenuItem(
                type: PlatformProvidedMenuItemType.minimizeWindow,
              ),
              PlatformProvidedMenuItem(
                type: PlatformProvidedMenuItemType.zoomWindow,
              ),
              PlatformMenuItemGroup(
                members: [
                  PlatformProvidedMenuItem(
                    type: PlatformProvidedMenuItemType.arrangeWindowsInFront,
                  ),
                ],
              ),
            ],
          ),
        ],
        child: child,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuBar(
          children: [
            SubmenuButton(
              menuChildren: [
                MenuItemButton(
                  shortcut: skrot(LogicalKeyboardKey.keyN),
                  onPressed: notatnik.nowa,
                  child: Text(l10n.menuNowa),
                ),
                if (pliki case final pliki?) ...[
                  MenuItemButton(
                    shortcut: skrot(LogicalKeyboardKey.keyO),
                    onPressed: pliki.otworz,
                    child: Text(l10n.plikiOtworz),
                  ),
                  SubmenuButton(
                    menuChildren: [
                      for (final plik in pliki.ostatnie)
                        MenuItemButton(
                          onPressed: plik.otworz,
                          child: Text(plik.nazwa),
                        ),
                      if (pliki.ostatnie.isEmpty)
                        MenuItemButton(child: Text(l10n.plikiBrakOstatnich)),
                    ],
                    child: Text(l10n.plikiOstatnie),
                  ),
                ],
                MenuItemButton(
                  shortcut: skrot(LogicalKeyboardKey.keyS),
                  onPressed: zapisz,
                  child: Text(l10n.menuZapisz),
                ),
                if (pliki != null)
                  MenuItemButton(
                    shortcut: skrot(LogicalKeyboardKey.keyS, shift: true),
                    onPressed: zapiszJako,
                    child: Text(l10n.plikiZapiszJako),
                  ),
                MenuItemButton(
                  shortcut: skrot(LogicalKeyboardKey.keyW),
                  onPressed: zamknij,
                  child: Text(l10n.menuZamknijNotatke),
                ),
                const Divider(),
                MenuItemButton(
                  shortcut: skrot(LogicalKeyboardKey.keyQ),
                  onPressed: zakoncz,
                  child: Text(l10n.menuZakoncz(l10n.tytulAplikacji)),
                ),
              ],
              child: Text(l10n.menuPlik),
            ),
            if (szukaj case final szukaj?)
              SubmenuButton(
                menuChildren: [
                  MenuItemButton(
                    shortcut: skrot(LogicalKeyboardKey.keyF),
                    onPressed: szukaj,
                    child: Text(l10n.skrotyZnajdz),
                  ),
                ],
                child: Text(l10n.skrotyEdycja),
              ),
            SubmenuButton(
              menuChildren: [
                CheckboxMenuButton(
                  value: pokazListe,
                  onChanged: (_) => przelaczListe(),
                  child: Text(l10n.menuPokazListe),
                ),
                const Divider(),
                for (final (:kod, :nazwa) in jezyki)
                  RadioMenuButton(
                    value: kod,
                    groupValue: jezyk,
                    onChanged: (_) => ustawJezyk(kod),
                    child: Text(nazwa),
                  ),
              ],
              child: Text(l10n.menuWidok),
            ),
          ],
        ),
        Expanded(child: child),
      ],
    );
  }
}
