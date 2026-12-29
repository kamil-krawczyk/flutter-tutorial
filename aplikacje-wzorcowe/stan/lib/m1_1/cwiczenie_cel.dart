import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../wspolne/aplikacja.dart';
import 'cel.dart';

void main() {
  runApp(
    ProviderScope(
      overrides: [celProvider.overrideWithValue(3)],
      child: const AplikacjaPrzykladu(ekran: EkranCelu()),
    ),
  );
}
