import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: ListaPrzepisow())),
  );
}

/// Przepis do pomiarów: nazwa, liczba składników i czas przygotowania.
typedef PrzepisNaLiscie = ({String nazwa, int skladniki, int minuty});

const _dania = ['Zupa', 'Sałatka', 'Placki', 'Gulasz', 'Risotto', 'Tarta'];
const _dodatki = ['z dyni', 'z pieczarkami', 'z cukinii', 'po góralsku'];

/// Długa, powtarzalna lista: tyle samo pracy w każdym buildzie.
final przepisy = List<PrzepisNaLiscie>.generate(
  2000,
  (i) => (
    nazwa:
        '${_dania[i % _dania.length]} ${_dodatki[i % _dodatki.length]} '
        '#${i + 1}',
    skladniki: 3 + i % 9,
    minuty: 10 + (i * 7) % 80,
  ),
);

class ListaPrzepisow extends StatelessWidget {
  const ListaPrzepisow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final schemat = ColorScheme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.wasmListaTytul(przepisy.length))),
      body: ListView.builder(
        itemCount: przepisy.length,
        itemBuilder: (context, i) {
          final przepis = przepisy[i];
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: schemat.primaryContainer,
              child: Text(przepis.nazwa.characters.first),
            ),
            title: Text(przepis.nazwa),
            subtitle: Text(
              l10n.wasmOpisPrzepisu(przepis.skladniki, przepis.minuty),
            ),
          );
        },
      ),
    );
  }
}
