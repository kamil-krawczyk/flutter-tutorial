import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../wspolne/aplikacja.dart';
import 'api_tablicy.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranSieci())));
}

/// Przyciski z zapytaniami do API tablicy i dziennik ich wyników.
class EkranSieci extends ConsumerStatefulWidget {
  const EkranSieci({super.key});

  @override
  ConsumerState<EkranSieci> createState() => _EkranSieciState();
}

class _EkranSieciState extends ConsumerState<EkranSieci> {
  final _email = TextEditingController();
  final _haslo = TextEditingController();
  final _dziennik = <String>[];

  @override
  void dispose() {
    _email.dispose();
    _haslo.dispose();
    super.dispose();
  }

  void _dopisz(String wpis) => setState(() => _dziennik.insert(0, wpis));

  /// Wysyła zapytanie i dopisuje wynik albo błąd do dziennika.
  Future<void> _zapytaj(
    String opis,
    Future<Odpowiedz> Function() wyslij,
  ) async {
    final l10n = context.l10n;
    try {
      final odpowiedz = await wyslij();
      _dopisz(
        l10n.siecOdpowiedz(
          opis,
          odpowiedz.status,
          odpowiedz.naglowki.join(', '),
        ),
      );
    } on http.ClientException catch (e) {
      _dopisz(l10n.siecBrakOdpowiedzi(opis, e.message));
    }
  }

  Future<void> _naZywo() async {
    final l10n = context.l10n;
    try {
      await for (final wiadomosc in ref.read(apiTablicyProvider).naZywo()) {
        _dopisz(l10n.siecWiadomosc(wiadomosc));
      }
    } on WebSocketChannelException catch (e) {
      _dopisz(l10n.siecBrakKanalu(e.message ?? ''));
    } on KanalZamkniety catch (e) {
      _dopisz(l10n.siecKanalZamkniety('${e.kod}', e.powod ?? ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final api = ref.watch(apiTablicyProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.siecTytul(api.adres.toString()))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _email,
                    decoration: InputDecoration(labelText: l10n.siecEmail),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextField(
                    controller: _haslo,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l10n.siecHaslo),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: () => _zapytaj('GET /api/info', api.wersja),
                  child: Text(l10n.siecWersja),
                ),
                FilledButton.tonal(
                  onPressed: () => _zapytaj(
                    'POST /api/auth/login',
                    () => api.zaloguj(_email.text.trim(), _haslo.text),
                  ),
                  child: Text(l10n.siecZaloguj),
                ),
                FilledButton.tonal(
                  onPressed: () => _zapytaj('GET /api/projects', api.projekty),
                  child: Text(l10n.siecProjekty),
                ),
                FilledButton.tonal(
                  onPressed: _naZywo,
                  child: Text(l10n.siecNaZywo),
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
