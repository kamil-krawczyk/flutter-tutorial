import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../l10n/app_localizations.dart';
import '../wspolne/aplikacja.dart';

part 'katalogi.g.dart';

void main() => runApp(
  const ProviderScope(child: AplikacjaPrzykladu(ekran: EkranKatalogow())),
);

enum Katalog { wsparcie, dokumenty, pamiec, tymczasowe, pobrane, domowy }

/// Katalogi z path_provider i zmienna HOME; null, gdy system ich nie zna.
@riverpod
Future<Map<Katalog, String?>> katalogi(Ref ref) async => {
  Katalog.wsparcie: (await getApplicationSupportDirectory()).path,
  Katalog.dokumenty: await _sciezka(getApplicationDocumentsDirectory),
  Katalog.pamiec: (await getApplicationCacheDirectory()).path,
  Katalog.tymczasowe: (await getTemporaryDirectory()).path,
  Katalog.pobrane: (await getDownloadsDirectory())?.path,
  Katalog.domowy: Platform.environment['HOME'],
};

/// Na Linuksie bez programu xdg-user-dir katalog dokumentów jest nieznany.
Future<String?> _sciezka(Future<Directory> Function() katalog) async {
  try {
    return (await katalog()).path;
  } on MissingPlatformDirectoryException {
    return null;
  }
}

String nazwaKatalogu(AppLocalizations l10n, Katalog katalog) =>
    switch (katalog) {
      Katalog.wsparcie => l10n.daneWsparcie,
      Katalog.dokumenty => l10n.daneDokumenty,
      Katalog.pamiec => l10n.danePamiec,
      Katalog.tymczasowe => l10n.daneTymczasowe,
      Katalog.pobrane => l10n.danePobrane,
      Katalog.domowy => l10n.daneDomowy,
    };

class EkranKatalogow extends ConsumerWidget {
  const EkranKatalogow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.daneKatalogi)),
      body: SelectionArea(
        child: switch (ref.watch(katalogiProvider)) {
          AsyncValue(:final error?) => Text('$error'),
          AsyncValue(value: final katalogi?) => ListView(
            children: [
              for (final MapEntry(key: katalog, value: sciezka)
                  in katalogi.entries)
                ListTile(
                  title: Text(nazwaKatalogu(l10n, katalog)),
                  subtitle: Text(sciezka ?? l10n.daneBrak),
                ),
            ],
          ),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}
