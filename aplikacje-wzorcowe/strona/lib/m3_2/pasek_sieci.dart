import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

/// Aplikacja z paskiem nad nią, widocznym tylko wtedy, gdy [siec] podała
/// false. Strumień tworzysz raz, poza build, żeby nie subskrybować go
/// od nowa przy każdej przebudowie.
class PasekSieci extends StatelessWidget {
  const PasekSieci({super.key, required this.siec, required this.child});

  final Stream<bool> siec;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final kolory = ColorScheme.of(context);
    return StreamBuilder<bool>(
      stream: siec,
      builder: (context, stan) => Column(
        children: [
          if (stan.data == false)
            Material(
              color: kolory.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(Icons.cloud_off, color: kolory.onTertiaryContainer),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.l10n.pwaBezSieci,
                        style: TextStyle(color: kolory.onTertiaryContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
