import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_2/notatnik.dart';

/// Alt+↑ i Alt+↓ przenoszą wybraną notatkę o jedno miejsce: klawiaturowa
/// alternatywa przeciągania (do CallbackShortcuts nad listą).
Map<ShortcutActivator, VoidCallback> skrotyPrzenoszenia(WidgetRef ref) {
  void przesun(int o) {
    final stan = ref.read(notatnikProvider);
    final z = stan.wybrana;
    if (z == null) return;
    final na = z + o;
    if (na < 0 || na >= stan.notatki.length) return;
    ref.read(notatnikProvider.notifier).przenies(z, na);
  }

  return {
    const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): () =>
        przesun(-1),
    const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): () =>
        przesun(1),
  };
}
