import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/link.dart';

import '../wspolne/aplikacja.dart';
import 'dane.dart';
import 'tytul_strony.dart';

/// Lista przepisów. Każdy wiersz jest prawdziwym linkiem: na webie Link
/// wstawia nad nim element `<a href="/przepis/…">`.
class EkranListy extends StatelessWidget {
  const EkranListy({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TytulStrony(
      tytul: l10n.adresListaTytul,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.adresListaTytul)),
        body: ListView(
          primary: true,
          children: [
            for (final przepis in przepisy)
              Link(
                uri: Uri(path: '/przepis/${przepis.id}'),
                builder: (context, otworz) => ListTile(
                  title: Text(przepis.nazwa),
                  subtitle: Text(l10n.adresMinuty(przepis.minuty)),
                  onTap: otworz,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Strona przepisu. SelectionArea pozwala zaznaczyć i skopiować tekst.
class EkranPrzepisu extends StatelessWidget {
  const EkranPrzepisu({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final przepis = znajdzPrzepis(id);
    if (przepis == null) return EkranBrakuStrony(adres: '/przepis/$id');
    final l10n = context.l10n;
    final style = TextTheme.of(context);
    return TytulStrony(
      tytul: przepis.nazwa,
      child: Scaffold(
        appBar: AppBar(title: Text(przepis.nazwa)),
        body: SelectionArea(
          child: ListView(
            primary: true,
            padding: const EdgeInsets.all(16),
            children: [
              // Jeden Text.rich zamiast wielu Text: SelectionArea skleja
              // teksty osobnych widgetów bez nowej linii.
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${l10n.adresMinuty(przepis.minuty)}\n\n'),
                    TextSpan(
                      text: '${l10n.adresSkladniki}\n',
                      style: style.titleMedium,
                    ),
                    for (final skladnik in przepis.skladniki)
                      TextSpan(text: '• $skladnik\n'),
                    TextSpan(
                      text: '\n${l10n.adresKroki}\n',
                      style: style.titleMedium,
                    ),
                    for (final (i, krok) in przepis.kroki.indexed)
                      TextSpan(text: '${i + 1}. $krok\n'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Strona dla adresu, który nie prowadzi do żadnego przepisu.
class EkranBrakuStrony extends StatelessWidget {
  const EkranBrakuStrony({super.key, required this.adres});

  final String adres;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TytulStrony(
      tytul: l10n.adresBrakStrony,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.adresBrakStrony)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.adresBrakOpis(adres)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/'),
                child: Text(l10n.adresDoListy),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
