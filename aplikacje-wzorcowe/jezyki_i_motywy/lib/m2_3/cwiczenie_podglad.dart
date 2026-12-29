import 'package:material_ui/material_ui.dart';

import '../m2_2/statusy.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import 'aplikacja_motywu.dart';

/// Karta projektu w podglądzie, który płynnie zmienia motyw
/// niezależnie od motywu aplikacji.
class PodgladKarty extends StatefulWidget {
  const PodgladKarty({super.key});

  @override
  State<PodgladKarty> createState() => _PodgladKartyState();
}

class _PodgladKartyState extends State<PodgladKarty> {
  var _ciemny = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          title: Text(context.l10n.animacjaCiemny),
          value: _ciemny,
          onChanged: (ciemny) => setState(() => _ciemny = ciemny),
        ),
        AnimatedTheme(
          data: motyw(_ciemny ? Brightness.dark : Brightness.light),
          duration: czasPrzejscia,
          curve: Curves.easeInOut,
          child: KartaProjektu(projektyPrzykladowe.first),
        ),
      ],
    );
  }
}
