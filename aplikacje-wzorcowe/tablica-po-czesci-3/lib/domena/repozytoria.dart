import 'model.dart';

/// Projekty zalogowanego użytkownika.
abstract interface class RepozytoriumProjektow {
  Future<List<Project>> pobierzProjekty();

  Future<List<Member>> pobierzCzlonkow(int projektId);

  /// Dodaje członka albo zmienia jego rolę. Rzuca [NiepoprawneDane]
  /// z polem `email`, gdy nie ma konta z tym adresem, i [OstatniWlasciciel].
  Future<void> ustawCzlonka(int projektId, String email, ProjectRole rola);

  /// Rzuca [OstatniWlasciciel], gdy to jedyny właściciel projektu.
  Future<void> usunCzlonka(int projektId, int uzytkownikId);
}

/// Lokalna kopia zadań projektu, tak jak widzi ją ekran.
typedef KopiaZadan = ({
  /// Zadania z serwera po id, potem nowe, w kolejności dodania.
  List<Task> zadania,

  /// Id zadań, których zmiana czeka na wysłanie.
  Set<int> niewyslane,

  /// Ile zmian czeka w kolejce (także usunięcia).
  int oczekujace,

  /// Czy kopia ma już stan z serwera.
  bool pobrana,
});

/// Co zrobiła synchronizacja. [konflikty]: opisy dla logu, po polsku,
/// z pakietu wspólnego.
typedef WynikSynchronizacji = ({int wyslane, List<String> konflikty});

/// Zadania w projektach. Zmiany trafiają najpierw do lokalnej kopii,
/// a na serwer przy synchronizacji, więc działają też bez sieci.
abstract interface class RepozytoriumZadan {
  /// Kopia projektu: od razu, a potem po każdej zmianie.
  Stream<KopiaZadan> obserwuj(int projektId);

  /// Nowe zadanie w kopii. Rzuca [NiepoprawneDane], gdy tytuł jest pusty
  /// albo za długi.
  Future<void> dodaj(int projektId, String tytul);

  Future<void> ustawZrobione(int projektId, int id, {required bool zrobione});

  /// Zmienia tytuł albo termin. Rzuca [NiepoprawneDane], gdy tytuł jest
  /// pusty albo za długi.
  Future<void> zmien(int projektId, int id, TaskPatch zmiana);

  Future<void> usun(int projektId, int id);

  /// Wysyła kolejkę zmian i pobiera zmiany innych. Rzuca, gdy serwer
  /// nie odpowiada; niewysłane zmiany zostają wtedy w kolejce.
  Future<WynikSynchronizacji> synchronizuj(int projektId);

  /// Numer ostatniej zmiany z serwera w kopii; null: kopii nie pobrano.
  /// Czeka na trwające operacje, np. pierwszą synchronizację.
  Future<int?> ostatniaZmiana(int projektId);

  /// Czy kopia jest pobrana i nic w niej nie czeka na wysłanie.
  Future<bool> aktualna(int projektId);

  /// Wprowadza do kopii zmianę z kanału na żywo. false: kopia nie jest
  /// [aktualna], więc zamiast tego trzeba ją zsynchronizować.
  Future<bool> zastosuj(int projektId, TaskChanged zmiana);

  /// Ile zmian we wszystkich kopiach użytkownika czeka na wysłanie.
  Future<int> oczekujaceRazem();

  /// Usuwa wszystkie kopie użytkownika, także niewysłane zmiany.
  Future<void> usunKopie();
}

/// Dane odrzucone przez walidację. [pola] to nazwy pól z błędami,
/// np. `title`.
class NiepoprawneDane implements Exception {
  const NiepoprawneDane(this.pola);

  final Set<String> pola;

  @override
  String toString() => 'NiepoprawneDane: $pola';
}

/// Serwer nie pozwolił zabrać projektowi ostatniego właściciela (409).
class OstatniWlasciciel implements Exception {
  const OstatniWlasciciel();
}
