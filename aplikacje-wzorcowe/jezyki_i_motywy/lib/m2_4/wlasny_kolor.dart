import 'package:material_ui/material_ui.dart';

import '../m2_1/anatomia.dart' show szesnastkowo;
import '../wspolne/aplikacja.dart';
import '../wspolne/tokeny.dart';

/// Okno wyboru własnego koloru: odcień, nasycenie i jasność (HSV).
/// Zwraca wybrany kolor albo null po anulowaniu.
Future<Color?> wybierzWlasnyKolor(BuildContext context, Color poczatkowy) =>
    showDialog<Color>(
      context: context,
      builder: (context) => _WlasnyKolor(HSVColor.fromColor(poczatkowy)),
    );

class _WlasnyKolor extends StatefulWidget {
  const _WlasnyKolor(this.poczatkowy);

  final HSVColor poczatkowy;

  @override
  State<_WlasnyKolor> createState() => _WlasnyKolorState();
}

class _WlasnyKolorState extends State<_WlasnyKolor> {
  late var _hsv = widget.poczatkowy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final teksty = MaterialLocalizations.of(context);
    final wymiary = context.wymiary;
    final kolor = _hsv.toColor();
    return AlertDialog(
      title: Text(l10n.akcentDialogTytul),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Próbka pokazuje dokładnie wybrany kolor, a nie rolę palety.
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: kolor,
              borderRadius: BorderRadius.circular(wymiary.promienMaly),
            ),
          ),
          SizedBox(height: wymiary.odstepSredni),
          Text(szesnastkowo(kolor), textAlign: TextAlign.center),
          Text(l10n.akcentOdcien),
          Slider(
            value: _hsv.hue,
            max: 360,
            onChanged: (v) => setState(() => _hsv = _hsv.withHue(v)),
          ),
          Text(l10n.akcentNasycenie),
          Slider(
            value: _hsv.saturation,
            onChanged: (v) => setState(() => _hsv = _hsv.withSaturation(v)),
          ),
          Text(l10n.akcentJasnosc),
          Slider(
            value: _hsv.value,
            onChanged: (v) => setState(() => _hsv = _hsv.withValue(v)),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(teksty.cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, kolor),
          child: Text(teksty.okButtonLabel),
        ),
      ],
    );
  }
}
