import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_2/menu.dart' show skrot;
import '../m1_2/notatnik.dart';
import '../wspolne/aplikacja.dart';

part 'drugi_widok.g.dart';

/// Numer notatki w drugim widoku albo null, gdy widok jest zamknięty.
@riverpod
class DrugiWidok extends _$DrugiWidok {
  @override
  int? build() => null;

  void pokaz(int numer) => state = numer;

  void zamknij() => state = null;
}

/// Okno z drugim widokiem obok [child]: zamiast drugiego okna systemu
/// panel w tym samym oknie, z tym samym stanem Riverpoda.
class ZDrugimWidokiem extends ConsumerWidget {
  const ZDrugimWidokiem({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final numer = ref.watch(drugiWidokProvider);
    void przelacz() {
      final widok = ref.read(drugiWidokProvider.notifier);
      final biezaca = ref.read(notatnikProvider).biezaca;
      if (numer != null) return widok.zamknij();
      if (biezaca != null) widok.pokaz(biezaca.numer);
    }

    return CallbackShortcuts(
      bindings: {skrot(LogicalKeyboardKey.keyP, shift: true): przelacz},
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: child),
          if (numer != null) ...[
            const VerticalDivider(width: 1),
            SizedBox(width: 320, child: PodgladNotatki(numer: numer)),
          ],
        ],
      ),
    );
  }
}

/// Drugi widok: tekst wybranej notatki, na żywo, tylko do odczytu.
class PodgladNotatki extends ConsumerWidget {
  const PodgladNotatki({super.key, required this.numer});

  final int numer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final notatki = ref.watch(notatnikProvider).notatki;
    final notatka = notatki.where((n) => n.numer == numer).firstOrNull;
    final widok = ref.read(drugiWidokProvider.notifier);
    return Material(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(width: 16),
              Expanded(
                child: DropdownButton<int>(
                  value: notatka?.numer,
                  isExpanded: true,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final n in notatki)
                      DropdownMenuItem(
                        value: n.numer,
                        child: Text(n.nazwa ?? l10n.menuBezNazwy(n.numer)),
                      ),
                  ],
                  onChanged: (numer) => widok.pokaz(numer!),
                ),
              ),
              IconButton(
                tooltip: l10n.zasobnikZamknijWidok,
                icon: const Icon(Icons.close),
                onPressed: widok.zamknij,
              ),
            ],
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: SelectableText(notatka?.tekst ?? l10n.menuPusto),
            ),
          ),
        ],
      ),
    );
  }
}
