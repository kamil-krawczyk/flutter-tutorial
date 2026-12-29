import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../dane/api.dart';
import '../../dane/konfiguracja.dart';
import '../../wspolne/rama.dart';

/// Pierwszy ekran, dopóki sesja wczytuje się z magazynu.
class EkranStartu extends StatelessWidget {
  const EkranStartu({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

/// Adres, który nie pasuje do żadnej trasy (errorBuilder routera).
class EkranNieZnaleziono extends StatelessWidget {
  const EkranNieZnaleziono({super.key, required this.adres});

  final Uri adres;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.nawigacjaNieZnalezionoTytul)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.l10n.nawigacjaNieZnalezionoTresc(izoluj('$adres'))),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: () => context.go('/projekty'),
              child: Text(context.l10n.nawigacjaDoProjektow),
            ),
          ],
        ),
      ),
    );
  }
}

/// Serwer odrzucił tę wersję aplikacji (426). Wyjścia nie ma: tylko
/// nowsza wersja. Wymaganą wersję podaje publiczny GET /api/info.
class EkranAktualizacji extends ConsumerWidget {
  const EkranAktualizacji({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motyw = Theme.of(context);
    final twoja = ref.watch(konfiguracjaProvider).wersjaAplikacji;
    final wymagana = ref.watch(infoSerweraProvider).value?.minimalnaWersja;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.system_update,
                size: 48,
                color: motyw.colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                context.l10n.aktualizacjaTytul,
                style: motyw.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(context.l10n.aktualizacjaTresc, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              Text(context.l10n.aktualizacjaTwojaWersja(twoja)),
              if (wymagana != null)
                Text(context.l10n.aktualizacjaWymaganaWersja(wymagana)),
            ],
          ),
        ),
      ),
    );
  }
}
