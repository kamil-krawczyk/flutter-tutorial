import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import 'konfiguracja.dart';
import 'polaczenie.dart';
import 'tokeny.dart';
import 'wersja.dart';

part 'api.g.dart';

/// Klient API z pakietu wspólnego. Odświeża tokeny po 401 i ponawia
/// żądania, które bezpiecznie powtórzyć. Tokeny trzyma w magazynie
/// trwałym (moduł 2.3).
@Riverpod(keepAlive: true)
TaskboardApi api(Ref ref) {
  final konfiguracja = ref.watch(konfiguracjaProvider);
  return TaskboardApi(
    konfiguracja.adresSerwera,
    client: KlientSprawdzajacyWersje(
      ref.watch(polaczenieProvider).klient,
      przyOdrzuceniu: () =>
          ref.read(wymaganaAktualizacjaProvider.notifier).zglos(),
    ),
    appVersion: konfiguracja.wersjaAplikacji,
    tokens: ref.watch(magazynTokenowProvider),
  );
}

/// Strategia ponawiania dla ProviderScope: Riverpod nie ponawia niczego.
/// Błędy sieci ponawia już TaskboardApi, a błędów 4xx ponawiać nie warto.
Duration? bezPonawiania(int proba, Object blad) => null;

/// Odpowiedź GET /api/info.
typedef InfoSerwera = ({
  int wersjaApi,
  DateTime czasSerwera,
  String? minimalnaWersja,
});

/// Dowód połączenia: publiczny endpoint, działa bez logowania.
@riverpod
Future<InfoSerwera> infoSerwera(Ref ref) async {
  final info = await ref.watch(apiProvider).info();
  return (
    wersjaApi: info['apiVersion'] as int,
    czasSerwera: dateFromJson(info['serverTime']),
    // Tylko gdy serwer ma ustawione MIN_APP_VERSION.
    minimalnaWersja: info['minAppVersion'] as String?,
  );
}
