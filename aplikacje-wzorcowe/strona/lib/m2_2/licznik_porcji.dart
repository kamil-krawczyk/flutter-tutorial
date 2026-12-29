import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

/// Najmniej i najwięcej porcji, które można wybrać.
const najmniejPorcji = 1;
const najwiecejPorcji = 12;

/// Licznik porcji: zwykły widżet Fluttera, nic nie wie o stronie HTML.
class LicznikPorcji extends StatelessWidget {
  const LicznikPorcji({
    super.key,
    required this.porcje,
    required this.poZmianie,
  });

  final int porcje;
  final ValueChanged<int> poZmianie;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton.outlined(
          tooltip: l10n.osadzanieMniej,
          icon: const Icon(Icons.remove),
          onPressed: porcje > najmniejPorcji
              ? () => poZmianie(porcje - 1)
              : null,
        ),
        SizedBox(
          width: 120,
          child: Text(
            l10n.osadzaniePorcje(porcje),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton.outlined(
          tooltip: l10n.osadzanieWiecej,
          icon: const Icon(Icons.add),
          onPressed: porcje < najwiecejPorcji
              ? () => poZmianie(porcje + 1)
              : null,
        ),
      ],
    );
  }
}
