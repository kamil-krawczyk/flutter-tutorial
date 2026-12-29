import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'klient_vm.dart' if (dart.library.js_interop) 'klient_web.dart';

/// Serwer z tool/ciasteczka.dart: --dart-define=CIASTECZKA=http://…
const adresCiasteczek = String.fromEnvironment(
  'CIASTECZKA',
  defaultValue: 'http://localhost:8081',
);

void main() {
  runApp(
    const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranCiasteczek())),
  );
}

/// Logowanie do serwera, który trzyma sesję w ciasteczku HttpOnly.
class EkranCiasteczek extends StatefulWidget {
  const EkranCiasteczek({super.key});

  @override
  State<EkranCiasteczek> createState() => _EkranCiasteczekState();
}

class _EkranCiasteczekState extends State<EkranCiasteczek> {
  final _zwykly = http.Client();
  final _zCiasteczkami = klientZCiasteczkami();
  var _wysylajCiasteczka = false;
  final _dziennik = <String>[];

  @override
  void dispose() {
    _zwykly.close();
    _zCiasteczkami.close();
    super.dispose();
  }

  void _dopisz(String wpis) => setState(() => _dziennik.insert(0, wpis));

  Future<void> _zapytaj(String metoda, String sciezka) async {
    final l10n = context.l10n;
    final klient = _wysylajCiasteczka ? _zCiasteczkami : _zwykly;
    final opis = '$metoda $sciezka';
    try {
      final odpowiedz = await klient.send(
        http.Request(metoda, Uri.parse(adresCiasteczek).resolve(sciezka)),
      );
      final tresc = await odpowiedz.stream.bytesToString();
      _dopisz(l10n.siecOdpowiedz(opis, odpowiedz.statusCode, tresc));
    } on http.ClientException catch (e) {
      _dopisz(l10n.siecBrakOdpowiedzi(opis, e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.siecCiasteczkaTytul(adresCiasteczek))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              title: Text(l10n.siecWysylajCiasteczka),
              value: _wysylajCiasteczka,
              onChanged: (wartosc) =>
                  setState(() => _wysylajCiasteczka = wartosc),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: () => _zapytaj('POST', '/zaloguj'),
                  child: Text(l10n.siecZaloguj),
                ),
                FilledButton.tonal(
                  onPressed: () => _zapytaj('GET', '/kto'),
                  child: Text(l10n.siecKto),
                ),
                FilledButton.tonal(
                  onPressed: () =>
                      _dopisz(l10n.siecCiasteczkaStrony(ciasteczkaStrony())),
                  child: Text(l10n.siecPokazCiasteczka),
                ),
              ],
            ),
            const Divider(height: 32),
            Expanded(
              child: SelectionArea(
                child: ListView(
                  children: [for (final wpis in _dziennik) Text(wpis)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
