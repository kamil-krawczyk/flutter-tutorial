import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../m1_2/dane.dart';
import '../wspolne/aplikacja.dart';
import 'przegladarka.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranListyZakupow())),
  );
}

/// Lista zakupów do zupy dyniowej: kopiowanie, udostępnianie i wydruk
/// przez API przeglądarki.
class EkranListyZakupow extends ConsumerWidget {
  const EkranListyZakupow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final przepis = przepisy.first;
    final ListaZakupow lista = (
      tytul: l10n.interopListaTytul(przepis.nazwa),
      pozycje: przepis.skladniki,
    );
    final ciemny = ref.watch(ciemnyMotywPrzegladarkiProvider).value;
    final jasnoscFluttera = MediaQuery.platformBrightnessOf(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(lista.tytul),
        actions: [
          IconButton(
            tooltip: l10n.interopKopiuj,
            icon: const Icon(Icons.copy),
            onPressed: () => _kopiuj(context, ref, lista),
          ),
          IconButton(
            tooltip: l10n.interopUdostepnij,
            icon: const Icon(Icons.share),
            onPressed: () => _udostepnij(context, ref, lista),
          ),
          IconButton(
            tooltip: l10n.interopDrukuj,
            icon: const Icon(Icons.print),
            onPressed: () => ref.read(przegladarkaProvider).drukuj(lista),
          ),
        ],
      ),
      body: ListView(
        primary: true,
        children: [
          for (final pozycja in lista.pozycje)
            ListTile(
              leading: const Icon(Icons.check_box_outline_blank),
              title: Text(pozycja),
            ),
          const Divider(),
          if (ciemny != null)
            ListTile(title: Text(l10n.interopMotyw('matchMedia', '$ciemny'))),
          ListTile(
            title: Text(
              l10n.interopMotyw(
                'platformBrightness',
                '${jasnoscFluttera == Brightness.dark}',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _kopiuj(
    BuildContext context,
    WidgetRef ref,
    ListaZakupow lista,
  ) async {
    final l10n = context.l10n;
    final komunikaty = ScaffoldMessenger.of(context);
    try {
      await ref.read(przegladarkaProvider).kopiujListe(lista);
      komunikaty.showSnackBar(SnackBar(content: Text(l10n.interopSkopiowano)));
    } on BladPrzegladarki catch (blad) {
      komunikaty.showSnackBar(SnackBar(content: Text(_opis(l10n, blad))));
    }
  }

  Future<void> _udostepnij(
    BuildContext context,
    WidgetRef ref,
    ListaZakupow lista,
  ) async {
    final l10n = context.l10n;
    final komunikaty = ScaffoldMessenger.of(context);
    final przegladarka = ref.read(przegladarkaProvider);
    // Na webie Uri.base to adres strony w pasku przeglądarki.
    final adres = Uri.base;
    try {
      if (przegladarka.umieUdostepniac) {
        await przegladarka.udostepnij(tytul: lista.tytul, adres: adres);
        return;
      }
      // Bez navigator.share: link do schowka. Zwykły tekst kopiuje sam
      // Flutter, bez js_interop.
      await Clipboard.setData(ClipboardData(text: adres.toString()));
      komunikaty.showSnackBar(
        SnackBar(content: Text(l10n.interopLinkSkopiowany)),
      );
    } on BladPrzegladarki catch (blad) {
      // AbortError: użytkownik zamknął okno udostępniania. To nie błąd.
      if (blad.nazwa == 'AbortError') return;
      komunikaty.showSnackBar(SnackBar(content: Text(_opis(l10n, blad))));
    } on PlatformException {
      // Clipboard.setData: przeglądarka odmówiła zapisu w schowku.
      komunikaty.showSnackBar(SnackBar(content: Text(l10n.interopBlad)));
    }
  }

  static String _opis(AppLocalizations l10n, BladPrzegladarki blad) =>
      switch (blad.nazwa) {
        'NotAllowedError' => l10n.interopBrakZgody,
        _ => l10n.interopBlad,
      };
}
