import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../dane/repozytoria_api.dart';
import '../../domena/model.dart';
import '../../domena/repozytoria.dart';

part 'czlonkowie.g.dart';

/// Członkowie projektu prosto z serwera: bez kopii offline, bo zmieniać
/// ich może tylko właściciel, i to tylko z połączeniem.
@riverpod
class Czlonkowie extends _$Czlonkowie {
  @override
  Future<List<Member>> build(int projektId) =>
      ref.watch(repozytoriumProjektowProvider).pobierzCzlonkow(projektId);

  RepozytoriumProjektow get _repozytorium =>
      ref.read(repozytoriumProjektowProvider);

  /// Dodaje członka albo zmienia rolę istniejącego. Błąd idzie do
  /// wywołującego (formularz), lista zostaje bez zmian.
  Future<void> ustaw(String email, ProjectRole rola) async {
    await _repozytorium.ustawCzlonka(projektId, email, rola);
    await _odswiez();
  }

  Future<void> usun(Member czlonek) async {
    await _repozytorium.usunCzlonka(projektId, czlonek.userId);
    await _odswiez();
  }

  /// Lista od nowa z serwera; do jej nadejścia widać poprzednią.
  Future<void> _odswiez() async {
    if (!ref.mounted) return;
    ref.invalidateSelf();
    await future;
  }
}
