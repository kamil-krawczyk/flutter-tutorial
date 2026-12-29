import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

/// Ekran z biblioteki odroczonej: najpierw pobiera jej kod (`zaladuj`,
/// czyli `loadLibrary`), potem buduje ekran (`buduj`). Gdy pobieranie
/// się nie uda, pokazuje błąd i przycisk ponowienia.
class Odroczony extends StatefulWidget {
  const Odroczony({super.key, required this.zaladuj, required this.buduj});

  final Future<void> Function() zaladuj;
  final WidgetBuilder buduj;

  @override
  State<Odroczony> createState() => _OdroczonyState();
}

class _OdroczonyState extends State<Odroczony> {
  late Future<void> _ladowanie = widget.zaladuj();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _ladowanie,
      builder: (context, stan) {
        if (stan.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (stan.hasError) {
          final l10n = context.l10n;
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 16,
                children: [
                  Text(l10n.rozmiarBladPobierania),
                  FilledButton(
                    onPressed: () => setState(() {
                      _ladowanie = widget.zaladuj();
                    }),
                    child: Text(l10n.rozmiarPonow),
                  ),
                ],
              ),
            ),
          );
        }
        return widget.buduj(context);
      },
    );
  }
}
