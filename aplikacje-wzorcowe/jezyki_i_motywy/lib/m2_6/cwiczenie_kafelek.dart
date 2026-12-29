import 'package:material_ui/material_ui.dart';

import '../m2_2/statusy.dart';
import '../wspolne/tokeny.dart';

/// Ćwiczenie 2: kafelek, który przy powiększonym tekście się psuje.
class KafelekZBledem extends StatelessWidget {
  const KafelekZBledem(this.projekt, {super.key});

  final Projekt projekt;

  @override
  Widget build(BuildContext context) {
    final wymiary = context.wymiary;
    return SizedBox(
      width: 160,
      height: 120,
      child: Card(
        child: Padding(
          padding: EdgeInsets.all(wymiary.odstepDuzy),
          child: Column(
            spacing: wymiary.odstepSredni,
            children: [
              Text(
                projekt.nazwa,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              LinearProgressIndicator(
                value: projekt.ukonczone / projekt.wszystkie,
              ),
              Text('${projekt.ukonczone}/${projekt.wszystkie}'),
            ],
          ),
        ),
      ),
    );
  }
}
