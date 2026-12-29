import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import '../domena/repozytoria.dart';
import 'api.dart';

part 'repozytoria_api.g.dart';

/// Projekty i ich członkowie przez REST.
class RepozytoriumProjektowApi implements RepozytoriumProjektow {
  RepozytoriumProjektowApi(this._api);

  final TaskboardApi _api;

  @override
  Future<List<Project>> pobierzProjekty() => _api.listProjects();

  @override
  Future<List<Member>> pobierzCzlonkow(int projektId) =>
      _api.listMembers(projektId);

  @override
  Future<void> ustawCzlonka(int projektId, String email, ProjectRole rola) =>
      _bledyDomeny(
        () =>
            _api.setMember(projektId, MemberRequest(email: email, role: rola)),
      );

  @override
  Future<void> usunCzlonka(int projektId, int uzytkownikId) =>
      _bledyDomeny(() => _api.removeMember(projektId, uzytkownikId));

  /// Odpowiedzi, które ekran członków pokazuje po swojemu, jako wyjątki
  /// domeny: 422 przy polu formularza, 409 jako osobny komunikat.
  Future<void> _bledyDomeny(Future<Object?> Function() zapytanie) async {
    try {
      await zapytanie();
    } on ApiException catch (blad) {
      throw switch (blad.status) {
        422 => NiepoprawneDane({for (final e in blad.problem.errors) e.field}),
        409 => const OstatniWlasciciel(),
        _ => blad,
      };
    }
  }
}

@Riverpod(keepAlive: true)
RepozytoriumProjektow repozytoriumProjektow(Ref ref) =>
    RepozytoriumProjektowApi(ref.watch(apiProvider));
