import 'dart:ui' show AppExitType;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';

/// Zamyka aplikację tak samo jak przycisk okna: przez onExitRequested,
/// które może wyjście anulować.
class PrzyciskZamknij extends StatelessWidget {
  const PrzyciskZamknij({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: context.l10n.oknoZamknij,
      onPressed: () =>
          ServicesBinding.instance.exitApplication(AppExitType.cancelable),
      icon: const Icon(Icons.close),
    );
  }
}
