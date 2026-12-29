import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'notatnik.dart';

/// Menu „Notatki” na pasku menu macOS. Kanał menu nie przenosi
/// zaznaczenia, więc wybrana notatka jest wyłączona.
PlatformMenu notatkiNatywnie(
  AppLocalizations l10n,
  StanNotatnika stan,
  void Function(int) wybierz,
) {
  return PlatformMenu(
    label: l10n.menuNotatki,
    menus: [
      for (final (i, notatka) in stan.notatki.indexed)
        PlatformMenuItem(
          label: l10n.menuBezNazwy(notatka.numer),
          onSelected: i == stan.wybrana ? null : () => wybierz(i),
        ),
    ],
  );
}

/// To samo menu na pasku w oknie: wybrana notatka zaznaczona.
SubmenuButton notatkiWOknie(
  AppLocalizations l10n,
  StanNotatnika stan,
  void Function(int) wybierz,
) {
  return SubmenuButton(
    menuChildren: [
      for (final (i, notatka) in stan.notatki.indexed)
        RadioMenuButton(
          value: i,
          groupValue: stan.wybrana,
          onChanged: (_) => wybierz(i),
          child: Text(l10n.menuBezNazwy(notatka.numer)),
        ),
    ],
    child: Text(l10n.menuNotatki),
  );
}
