import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'wspolne/aplikacja.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStartowy())),
  );
}

/// Opis tego, w czym działa kod Darta. Stałe kIsWeb, kIsWasm i kDebugMode
/// ustala kompilator, więc w każdym buildzie zostaje tylko jedna gałąź.
String opisKompilatora(AppLocalizations l10n) {
  if (kIsWasm) return l10n.startWasm;
  if (!kIsWeb) return l10n.startVm;
  return kDebugMode ? l10n.startDdc : l10n.startDart2js;
}

class EkranStartowy extends StatelessWidget {
  const EkranStartowy({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tytulAplikacji)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.startPowitanie,
              style: TextTheme.of(context).headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(opisKompilatora(l10n)),
          ],
        ),
      ),
    );
  }
}
