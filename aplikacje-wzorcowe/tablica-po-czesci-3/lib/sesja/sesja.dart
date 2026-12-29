import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../dane/api.dart';
import '../dane/preferencje.dart';
import '../dane/tokeny.dart';

part 'sesja.g.dart';

/// Stan sesji: każdy przypadek prowadzi do innego ekranu albo komunikatu.
sealed class StanSesji {
  const StanSesji();
}

/// Nikt się nie zalogował albo użytkownik się wylogował.
final class BrakSesji extends StanSesji {
  const BrakSesji();
}

final class Zalogowany extends StanSesji {
  const Zalogowany(this.email);

  final String email;
}

/// Serwer zakończył sesję: odświeżenie tokenów się nie udało.
final class SesjaWygasla extends StanSesji {
  const SesjaWygasla();
}

/// Sesja całej aplikacji. Na starcie wczytuje się z magazynu, dlatego
/// jest asynchroniczna.
@Riverpod(keepAlive: true)
class Sesja extends _$Sesja {
  static const kluczEmail = 'email';

  @override
  Future<StanSesji> build() async {
    final tokeny = ref.watch(magazynTokenowProvider);
    final preferencje = ref.watch(preferencjeProvider);
    // Tokeny zniknęły, a nikt się nie wylogował: koniec sesji na serwerze.
    final wygasniecie = tokeny.usuniete.listen((_) {
      if (state.value is Zalogowany) state = const AsyncData(SesjaWygasla());
    });
    ref.onDispose(wygasniecie.cancel);
    final email = await preferencje.getString(kluczEmail);
    final para = await tokeny.read();
    return email != null && para != null
        ? Zalogowany(email)
        : const BrakSesji();
  }

  Future<void> zaloguj(String email, String haslo) async {
    await ref
        .read(apiProvider)
        .login(
          LoginRequest(
            Credentials(email: email, password: haslo),
            device: nazwaUrzadzenia(),
          ),
        );
    final adres = normalizeEmail(email);
    await ref.read(preferencjeProvider).setString(kluczEmail, adres);
    if (!ref.mounted) return;
    state = AsyncData(Zalogowany(adres));
  }

  Future<void> wyloguj() async {
    // Najpierw stan: router od razu pokaże logowanie, a usunięcie tokenów
    // poniżej nie zostanie wzięte za wygaśnięcie sesji.
    state = const AsyncData(BrakSesji());
    await ref.read(preferencjeProvider).remove(kluczEmail);
    try {
      await ref.read(apiProvider).logout();
    } on Exception {
      // Serwer nie odpowiedział, ale TaskboardApi i tak usunął tokeny.
    }
  }
}

/// Nazwa na liście sesji użytkownika (taskboard_client sessions).
String nazwaUrzadzenia() =>
    'Tablica (${kIsWeb ? 'web' : defaultTargetPlatform.name})';
