import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/app_localizations_en.dart';
import '../l10n/app_localizations_pl.dart';

/// Tłumaczenia języka [jezyk], których localeName zawiera region (en_GB),
/// więc daty i liczby z formatem w ARB są formatowane według regionu.
AppLocalizations tlumaczeniaZRegionem(Locale jezyk) =>
    switch (jezyk.languageCode) {
      'en' => AppLocalizationsEn(jezyk.toString()),
      'pl' => AppLocalizationsPl(jezyk.toString()),
      // Język bez wpisu: zwykłe tłumaczenia, bez regionu.
      _ => lookupAppLocalizations(jezyk),
    };

/// Delegat, który zastępuje wygenerowany AppLocalizations.delegate.
class TlumaczeniaZRegionemDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const TlumaczeniaZRegionemDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.delegate.isSupported(locale);

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(tlumaczeniaZRegionem(locale));

  @override
  bool shouldReload(TlumaczeniaZRegionemDelegate old) => false;
}

/// Lista dla MaterialApp.localizationsDelegates zamiast
/// AppLocalizations.localizationsDelegates.
const delegatyZRegionem = <LocalizationsDelegate<dynamic>>[
  TlumaczeniaZRegionemDelegate(),
  ...GlobalMaterialLocalizations.delegates,
];
