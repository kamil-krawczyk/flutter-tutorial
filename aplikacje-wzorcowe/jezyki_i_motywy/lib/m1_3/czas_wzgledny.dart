import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';

/// Opisuje chwilę [kiedy] względem [teraz]: „przed chwilą”, „5 minut temu”,
/// „wczoraj”, „3 dni temu”, a starsze daty bezwzględnie.
String czasWzgledny(
  DateTime kiedy,
  DateTime teraz,
  AppLocalizations l10n,
  String jezyk,
) {
  // Daty z serwera bywają w UTC: porównujemy zawsze czas lokalny.
  final lokalnie = kiedy.toLocal();
  final roznica = teraz.difference(lokalnie);
  if (roznica.inMinutes < 1) return l10n.formatyPrzedChwila;
  if (roznica.inHours < 1) return l10n.formatyMinutTemu(roznica.inMinutes);

  final dni = _dzien(teraz).difference(_dzien(lokalnie)).inDays;
  if (dni == 0) return l10n.formatyGodzinTemu(roznica.inHours);
  if (dni == 1) return l10n.formatyWczoraj;
  if (dni < 7) return l10n.formatyDniTemu(dni);
  return DateFormat.yMMMd(jezyk).format(lokalnie);
}

/// Dzień kalendarzowy jako północ UTC. Różnica dwóch takich dat to zawsze
/// pełne doby, także w dniu zmiany czasu (doba lokalna ma wtedy 23 lub 25 h).
DateTime _dzien(DateTime chwila) =>
    DateTime.utc(chwila.year, chwila.month, chwila.day);
