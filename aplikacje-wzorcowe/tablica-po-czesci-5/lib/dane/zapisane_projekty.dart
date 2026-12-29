import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

/// Ostatnia lista projektów użytkownika w preferencjach (web 4.1). Bez
/// sieci ekran projektu bierze z niej nazwę i rolę, a zadania z kopii
/// w drift: aplikacja otwiera się z pamięci podręcznej i ma co pokazać.
class ZapisaneProjekty {
  ZapisaneProjekty(this._preferencje, String uzytkownik)
    : _klucz = 'projekty:$uzytkownik';

  final SharedPreferencesAsync _preferencje;
  final String _klucz;

  Future<void> zapisz(List<Project> projekty) => _preferencje.setString(
    _klucz,
    jsonEncode([for (final projekt in projekty) projekt.toJson()]),
  );

  /// Null, gdy nic nie zapisano albo zapis jest nieczytelny.
  Future<List<Project>?> wczytaj() async {
    final json = await _preferencje.getString(_klucz);
    if (json == null) return null;
    try {
      return switch (jsonDecode(json)) {
        final List<Object?> lista => [
          for (final projekt in lista)
            Project.fromJson(projekt as Map<String, Object?>),
        ],
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }
}
