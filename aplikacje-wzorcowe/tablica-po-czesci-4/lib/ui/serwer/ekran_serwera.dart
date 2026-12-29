import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../dane/api.dart';
import '../../dane/konfiguracja.dart';
import '../../domena/model.dart';
import '../../wspolne/rama.dart';
import '../../wspolne/tokeny.dart';

/// Adres serwera i wynik GET /api/info: dowód, że aplikacja się łączy.
class EkranSerwera extends ConsumerWidget {
  const EkranSerwera({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adres = ref.watch(konfiguracjaProvider).adresSerwera;
    final info = ref.watch(infoSerweraProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.serwerTytul)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(context.l10n.serwerAdres(izoluj('$adres'))),
                  const SizedBox(height: 24),
                  switch (info) {
                    AsyncData(:final value, isLoading: false) => Polaczono(
                      info: value,
                    ),
                    AsyncError(:final error, isLoading: false) =>
                      BrakPolaczenia(blad: error),
                    // Trwa sprawdzanie, także ponowne: stary wynik
                    // nie może udawać aktualnego.
                    _ => const CircularProgressIndicator(),
                  },
                  const SizedBox(height: 24),
                  FilledButton.tonal(
                    onPressed: info.isLoading
                        ? null
                        : () => ref.invalidate(infoSerweraProvider),
                    child: Text(context.l10n.serwerSprawdzPonownie),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Polaczono extends StatelessWidget {
  const Polaczono({super.key, required this.info});

  final InfoSerwera info;

  @override
  Widget build(BuildContext context) {
    final motyw = Theme.of(context);
    return Column(
      children: [
        Icon(Icons.cloud_done, size: 48, color: context.statusy.sukces.kolor),
        const SizedBox(height: 8),
        Text(context.l10n.serwerPolaczono, style: motyw.textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(context.l10n.serwerWersjaApi(info.wersjaApi)),
        Text(context.l10n.serwerCzas(info.czasSerwera.toLocal())),
      ],
    );
  }
}

class BrakPolaczenia extends StatelessWidget {
  const BrakPolaczenia({super.key, required this.blad});

  final Object blad;

  @override
  Widget build(BuildContext context) {
    final motyw = Theme.of(context);
    return Column(
      children: [
        Icon(Icons.cloud_off, size: 48, color: motyw.colorScheme.error),
        const SizedBox(height: 8),
        Text(
          switch (blad) {
            // Serwer odpowiedział, ale kodem błędu (np. 426, 503).
            ApiException(:final status) => context.l10n.serwerBladOdpowiedzi(
              status,
            ),
            // Brak odpowiedzi: serwer nie działa, CORS, certyfikat.
            _ => context.l10n.serwerBrakPolaczenia,
          },
          style: motyw.textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
