import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import 'api.dart';
import 'polaczenie.dart';

export 'package:taskboard_shared/taskboard_shared.dart'
    show
        LiveAccessLost,
        LiveConnected,
        LiveDisconnected,
        LiveResyncNeeded,
        LiveSessionEnded,
        LiveTaskChanged,
        LiveUpdate,
        LiveUpgradeRequired;

/// Obserwator projektu na żywo (LiveWatcher z pakietu wspólnego) na
/// połączeniu aplikacji. Zamyka kanał, gdy [ref] zostaje zniszczony.
LiveWatcher obserwatorProjektu(Ref ref, int projektId) {
  final obserwator = LiveWatcher(
    ref.watch(apiProvider),
    projektId,
    connect: ref.watch(polaczenieProvider).otworzKanal,
  );
  ref.onDispose(obserwator.stop);
  return obserwator;
}
