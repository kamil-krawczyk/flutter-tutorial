import '../m1_2/zadanie.dart';
import '../m1_3/repozytorium.dart';

/// Serwer nie zna zadania o tym id (w prawdziwym API: odpowiedź 404).
class BrakZadania implements Exception {
  const BrakZadania(this.id);

  final int id;

  @override
  String toString() => 'BrakZadania: nie ma zadania $id';
}

/// Zapytanie o jedno zadanie, jak `GET /tasks/<id>` w backendzie.
/// Udawany serwer z modułu 1.3 oddaje tylko całą listę, więc wybieramy z niej.
extension ZapytanieOZadanie on RepozytoriumZadan {
  Future<Zadanie> pobierzZadanie(int id) async {
    for (final zadanie in await pobierz()) {
      if (zadanie.id == id) return zadanie;
    }
    throw BrakZadania(id);
  }
}
