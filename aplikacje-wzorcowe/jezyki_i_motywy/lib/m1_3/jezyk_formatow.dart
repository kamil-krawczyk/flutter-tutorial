import 'package:material_ui/material_ui.dart';

/// Skrót: język do formatowania dat i liczb w kodzie.
extension JezykFormatow on BuildContext {
  /// Wybrany język razem z regionem (en_GB, pl_PL), w zapisie, który
  /// rozumie intl. Region decyduje o formacie, a context.l10n.localeName
  /// zawiera tylko język pliku ARB (en, pl).
  String get jezykFormatow => Localizations.localeOf(this).toString();
}
