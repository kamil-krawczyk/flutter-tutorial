import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';
import '../wspolne/motyw.dart';
import '../wspolne/wybor_jezyka.dart';
import 'jezyk.dart';

/// Rama przykładów z językiem z providera zamiast z --dart-define.
class AplikacjaJezyka extends ConsumerWidget {
  const AplikacjaJezyka({super.key, required this.ekran});

  final Widget ekran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.tytulAplikacji,
      theme: motyw(Brightness.light),
      darkTheme: motyw(Brightness.dark),
      themeMode: trybMotywuUruchomienia(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: ref.watch(jezykAplikacjiProvider),
      localeListResolutionCallback: wybierzJezyk,
      builder: (context, child) {
        // Tylko dla bibliotek, które formatują bez parametru języka.
        Intl.defaultLocale = Localizations.localeOf(context).toString();
        return child!;
      },
      debugShowCheckedModeBanner: false,
      home: ekran,
    );
  }
}
