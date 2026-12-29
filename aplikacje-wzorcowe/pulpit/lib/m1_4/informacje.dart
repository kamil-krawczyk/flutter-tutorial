import 'package:material_ui/material_ui.dart';

import '../m1_2/notatnik.dart';
import '../wspolne/aplikacja.dart';

/// Okno z liczbą znaków, słów i linii notatki. Treść leży w SelectionArea,
/// więc można ją zaznaczyć myszą i skopiować.
Future<void> pokazInformacje(BuildContext context, Notatka notatka) {
  final l10n = context.l10n;
  final tekst = notatka.tekst;
  final slowa = tekst.split(RegExp(r'\s+')).where((s) => s.isNotEmpty);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(notatka.nazwa ?? l10n.menuBezNazwy(notatka.numer)),
      content: SelectionArea(
        // Jeden Text, nie trzy: zaznaczenie kilku osobnych Text kopiuje się
        // bez znaków nowej linii między nimi.
        child: Text(
          [
            l10n.myszZnaki(tekst.characters.length),
            l10n.myszSlowa(slowa.length),
            l10n.myszLinie('\n'.allMatches(tekst).length + 1),
          ].join('\n'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.myszZamknij),
        ),
      ],
    ),
  );
}
