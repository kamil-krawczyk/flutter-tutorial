import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../m1_1/lista_przepisow.dart';
import '../wspolne/aplikacja.dart';

void main() {
  runApp(
    const ProviderScope(
      child: AplikacjaPrzykladu(ekran: ListaPrzewijanaKlawiatura()),
    ),
  );
}

/// Lista z modułu 1.1, którą przewijają też PageDown, PageUp, spacja
/// i strzałki, jak zwykłą stronę w przeglądarce.
class ListaPrzewijanaKlawiatura extends StatelessWidget {
  const ListaPrzewijanaKlawiatura({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.wasmListaTytul(przepisy.length))),
      body: ListView.builder(
        // Główna lista ekranu: skróty przewijania trafiają do niej
        // także wtedy, gdy nic nie ma fokusu.
        primary: true,
        itemCount: przepisy.length,
        itemBuilder: (context, i) => ListTile(
          title: Text(przepisy[i].nazwa),
          subtitle: Text(
            l10n.wasmOpisPrzepisu(przepisy[i].skladniki, przepisy[i].minuty),
          ),
        ),
      ),
    );
  }
}
