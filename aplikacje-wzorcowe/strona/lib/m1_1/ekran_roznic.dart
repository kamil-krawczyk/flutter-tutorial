import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../wspolne/aplikacja.dart';
import 'roznice.dart';

void main() {
  runApp(const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranRoznic())));
}

class EkranRoznic extends StatefulWidget {
  const EkranRoznic({super.key});

  @override
  State<EkranRoznic> createState() => _EkranRoznicState();
}

class _EkranRoznicState extends State<EkranRoznic> {
  final _wyniki = zbadajRoznice();

  @override
  void initState() {
    super.initState();
    // Te same wyniki w konsoli przeglądarki: łatwo je skopiować.
    _wyniki.then(
      (w) => w.forEach((wyrazenie, wynik) {
        debugPrint('$wyrazenie → $wynik');
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.wasmRozniceTytul)),
      body: FutureBuilder(
        future: _wyniki,
        builder: (context, stan) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(opisKompilatora(l10n)),
            const SizedBox(height: 16),
            for (final MapEntry(key: wyrazenie, value: wynik)
                in stan.data?.entries ?? const <MapEntry<String, String>>[])
              ListTile(title: Text(wyrazenie), subtitle: SelectableText(wynik)),
          ],
        ),
      ),
    );
  }
}
