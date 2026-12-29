import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranStatusow())),
  );
}

/// Status projektu. Nazwy wartości to klucze `select` w ARB.
enum StatusProjektu { gotowe, wToku, zagrozone, zablokowane }

/// Projekt na tablicy: nazwa to dane, więc się jej nie tłumaczy.
typedef Projekt = ({
  String nazwa,
  StatusProjektu status,
  int ukonczone,
  int wszystkie,
});

const projektyPrzykladowe = <Projekt>[
  (
    nazwa: 'Strona',
    status: StatusProjektu.gotowe,
    ukonczone: 12,
    wszystkie: 12,
  ),
  (
    nazwa: 'Aplikacja',
    status: StatusProjektu.wToku,
    ukonczone: 5,
    wszystkie: 9,
  ),
  (
    nazwa: 'Raport',
    status: StatusProjektu.zagrozone,
    ukonczone: 2,
    wszystkie: 7,
  ),
  (
    nazwa: 'Sklep',
    status: StatusProjektu.zablokowane,
    ukonczone: 0,
    wszystkie: 4,
  ),
];

/// Kolory statusu z motywu: trzy z tokenów, „zablokowane” z ról error.
KolorStatusu koloryStatusu(BuildContext context, StatusProjektu status) {
  final statusy = context.statusy;
  final schemat = Theme.of(context).colorScheme;
  return switch (status) {
    StatusProjektu.gotowe => statusy.sukces,
    StatusProjektu.wToku => statusy.informacja,
    StatusProjektu.zagrozone => statusy.ostrzezenie,
    StatusProjektu.zablokowane => (
      kolor: schemat.error,
      naKolorze: schemat.onError,
      kontener: schemat.errorContainer,
      naKontenerze: schemat.onErrorContainer,
    ),
  };
}

/// Projekty i ich statusy: kolory, odstępy i promienie tylko z motywu.
class EkranStatusow extends StatelessWidget {
  const EkranStatusow({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.tokenyTytul)),
      body: const ListaProjektow(),
    );
  }
}

/// Karty projektów; używa jej też moduł 2.3.
class ListaProjektow extends StatelessWidget {
  const ListaProjektow({super.key});

  @override
  Widget build(BuildContext context) {
    final wymiary = context.wymiary;
    return ListView(
      padding: EdgeInsets.all(wymiary.odstepSredni),
      children: [
        for (final projekt in projektyPrzykladowe) KartaProjektu(projekt),
      ],
    );
  }
}

class KartaProjektu extends StatelessWidget {
  const KartaProjektu(this.projekt, {super.key});

  final Projekt projekt;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wymiary = context.wymiary;
    final tekst = Theme.of(context).textTheme;
    final kolory = koloryStatusu(context, projekt.status);
    return Card(
      child: Padding(
        padding: EdgeInsets.all(wymiary.odstepDuzy),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: wymiary.odstepSredni,
          children: [
            Row(
              spacing: wymiary.odstepSredni,
              children: [
                Expanded(child: Text(projekt.nazwa, style: tekst.titleMedium)),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: wymiary.odstepSredni,
                    vertical: wymiary.odstepMaly,
                  ),
                  decoration: BoxDecoration(
                    color: kolory.kontener,
                    borderRadius: BorderRadius.circular(wymiary.promienMaly),
                  ),
                  child: Text(
                    l10n.tokenyStatus(projekt.status.name),
                    style: tekst.labelMedium?.copyWith(
                      color: kolory.naKontenerze,
                    ),
                  ),
                ),
              ],
            ),
            Text(l10n.arbUkonczono(projekt.ukonczone, projekt.wszystkie)),
            LinearProgressIndicator(
              value: projekt.ukonczone / projekt.wszystkie,
              color: kolory.kolor,
              backgroundColor: kolory.kontener,
              borderRadius: BorderRadius.circular(wymiary.promienMaly),
            ),
          ],
        ),
      ),
    );
  }
}
