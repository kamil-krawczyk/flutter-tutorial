// Plik: packages/taskboard_server/lib/src/data/sqlite_repository.dart
import 'package:sqlite3/sqlite3.dart';
import 'package:taskboard_shared/taskboard_shared.dart';

import 'repository.dart';
import 'transactions.dart';

/// Repozytorium na bazie SQLite. Metody są `async` tylko z nazwy:
/// `package:sqlite3` działa synchronicznie (moduł 3.5).
class SqliteRepository implements TaskboardRepository {
  final Database _db;
  final DateTime Function() _now;

  SqliteRepository(this._db, {DateTime Function()? now})
    : _now = now ?? (() => DateTime.now().toUtc());

  String _timestamp() => dateToJson(_now());

  @override
  Future<List<Project>> listProjects(int userId) async => [
    for (final row in _db.select(
      'SELECT p.*, m.role FROM projects p '
      'JOIN project_members m ON m.project_id = p.id '
      'WHERE m.user_id = ? ORDER BY p.id',
      [userId],
    ))
      _project(row),
  ];

  @override
  Future<Project?> getProject(int id, {required int userId}) async => _db
      .select(
        'SELECT p.*, m.role FROM projects p '
        'JOIN project_members m ON m.project_id = p.id '
        'WHERE p.id = ? AND m.user_id = ?',
        [id, userId],
      )
      .map(_project)
      .firstOrNull;

  @override
  Future<Project> createProject(
    NewProject input, {
    required int ownerId,
  }) async => _db.transaction(() {
    final row = _db.select(
      'INSERT INTO projects (name, created_at) VALUES (?, ?) RETURNING *',
      [input.name.trim(), _timestamp()],
    ).single;
    _db.execute(
      "INSERT INTO project_members (project_id, user_id, role) "
      "VALUES (?, ?, 'owner')",
      [row['id'], ownerId],
    );
    return _project({...row, 'role': 'owner'});
  });

  @override
  Future<ProjectRole?> roleFor(int projectId, int userId) async {
    final row = _db.select(
      'SELECT role FROM project_members WHERE project_id = ? AND user_id = ?',
      [projectId, userId],
    ).firstOrNull;
    return row == null ? null : ProjectRole.fromJson(row['role']);
  }

  @override
  Future<int?> projectOfTask(int taskId) async =>
      _db.select('SELECT project_id FROM tasks WHERE id = ?', [
            taskId,
          ]).firstOrNull?['project_id']
          as int?;

  @override
  Future<List<Member>> listMembers(int projectId) async => [
    for (final row in _db.select(
      'SELECT m.user_id, u.email, m.role FROM project_members m '
      'JOIN users u ON u.id = m.user_id WHERE m.project_id = ? '
      'ORDER BY u.email',
      [projectId],
    ))
      _member(row),
  ];

  @override
  Future<Member?> setMember(
    int projectId,
    String email,
    ProjectRole role,
  ) async => _db.transaction(() {
    // Tylko potwierdzone adresy: inaczej dostęp dostałby ktoś, kto założył
    // konto na cudzy e-mail.
    final user = _db.select(
      'SELECT id FROM users WHERE email = ? AND email_verified = 1',
      [normalizeEmail(email)],
    ).firstOrNull;
    if (user == null) return null;
    _db.execute(
      'INSERT INTO project_members (project_id, user_id, role) VALUES (?, ?, ?) '
      'ON CONFLICT (project_id, user_id) DO UPDATE SET role = excluded.role',
      [projectId, user['id'], role.name],
    );
    _ensureOwner(projectId);
    return _member(
      _db.select(
        'SELECT m.user_id, u.email, m.role FROM project_members m '
        'JOIN users u ON u.id = m.user_id '
        'WHERE m.project_id = ? AND m.user_id = ?',
        [projectId, user['id']],
      ).single,
    );
  });

  @override
  Future<bool> removeMember(int projectId, int userId) async =>
      _db.transaction(() {
        _db.execute(
          'DELETE FROM project_members WHERE project_id = ? AND user_id = ?',
          [projectId, userId],
        );
        if (_db.updatedRows == 0) return false;
        _ensureOwner(projectId);
        return true;
      });

  /// Wywoływane W TRANSAKCJI po zmianie członków: wyjątek ją wycofa.
  void _ensureOwner(int projectId) {
    final owners = _db.select(
      "SELECT count(*) AS n FROM project_members "
      "WHERE project_id = ? AND role = 'owner'",
      [projectId],
    ).single['n'];
    if (owners == 0) throw const LastOwner();
  }

  @override
  Future<List<int>?> deleteProject(int id) async => _db.transaction(() {
    // Identyfikatory zadań odczytane w tej samej transakcji co usunięcie:
    // nikt nie doda zadania między odczytem a DELETE.
    final taskIds = [
      for (final row in _db.select(
        'SELECT id FROM tasks WHERE project_id = ?',
        [id],
      ))
        row['id'] as int,
    ];
    _db.execute('DELETE FROM projects WHERE id = ?', [id]);
    return _db.updatedRows == 0 ? null : taskIds;
  });

  @override
  Future<List<Task>> listTasks(
    int projectId, {
    bool? done,
    String? query,
    int? afterId,
    required int limit,
  }) async {
    final rows = _db.select(
      '''
      SELECT * FROM tasks
      WHERE project_id = ?1
        AND (?2 IS NULL OR done = ?2)
        AND (?3 IS NULL OR id > ?3)
        AND (?5 IS NULL OR id IN (
          SELECT rowid FROM tasks_fts WHERE tasks_fts MATCH ?5))
      ORDER BY id
      LIMIT ?4
      ''',
      [projectId, done, afterId, limit, ftsQuery(query)],
    );
    return [for (final row in rows) _task(row)];
  }

  @override
  Future<Task?> getTask(int id) async => _db
      .select('SELECT * FROM tasks WHERE id = ?', [id])
      .map(_task)
      .firstOrNull;

  @override
  Future<Task> createTask(int projectId, NewTask input) async => _task(
    _db
        .select(
          '''
      INSERT INTO tasks (project_id, title, due, updated_at)
      VALUES (?, ?, ?, ?)
      RETURNING *
      ''',
          [projectId, input.title.trim(), _date(input.due), _timestamp()],
        )
        .single,
  );

  @override
  Future<Task?> updateTask(int id, TaskPatch patch) async {
    final due = patch.due;
    // Jedno UPDATE: niezmienione pola zostają dzięki coalesce, a wersja
    // rośnie atomowo w bazie, nie w kodzie. Warunek na wersję sprawia, że
    // zmiana oparta na nieaktualnych danych nie zmienia żadnego wiersza.
    final rows = _db.select(
      '''
      UPDATE tasks SET
        title = coalesce(?1, title),
        done = coalesce(?2, done),
        due = CASE WHEN ?3 THEN ?4 ELSE due END,
        version = version + 1,
        updated_at = ?5
      WHERE id = ?6 AND (?7 IS NULL OR version = ?7)
      RETURNING *
      ''',
      [
        patch.title?.trim(),
        patch.done,
        due != null,
        _date(due?.value),
        _timestamp(),
        id,
        patch.version,
      ],
    );
    if (rows.isNotEmpty) return _task(rows.single);
    // Nic nie zmieniono: albo zadania nie ma, albo wersja się nie zgadza.
    final current = await getTask(id);
    if (current == null) return null;
    throw VersionConflict(current);
  }

  @override
  Future<bool> deleteTask(int id) async {
    _db.execute('DELETE FROM tasks WHERE id = ?', [id]);
    return _db.updatedRows > 0;
  }

  static String? _date(DateTime? date) =>
      date == null ? null : dateToJson(date);

  static Project _project(Map<String, Object?> row) => Project(
    id: row['id'] as int,
    name: row['name'] as String,
    createdAt: dateFromJson(row['created_at']),
    role: ProjectRole.fromJson(row['role']),
  );

  static Member _member(Row row) => Member(
    userId: row['user_id'] as int,
    email: row['email'] as String,
    role: ProjectRole.fromJson(row['role']),
  );

  static Task _task(Row row) => Task(
    id: row['id'] as int,
    projectId: row['project_id'] as int,
    title: row['title'] as String,
    done: row['done'] == 1,
    due: switch (row['due']) {
      null => null,
      final due => dateFromJson(due),
    },
    version: row['version'] as int,
    updatedAt: dateFromJson(row['updated_at']),
  );
}

/// Zamienia tekst od użytkownika na bezpieczne zapytanie FTS5: każde słowo
/// w cudzysłowie (operatory i znaki specjalne tracą znaczenie) z `*`
/// (dopasowanie początku słowa). Zwraca `null` dla pustego tekstu.
String? ftsQuery(String? text) {
  final words = (text ?? '')
      .replaceAll('\u0000', ' ') // NUL ucina zapytanie FTS5 w połowie
      .replaceAll('ł', 'l')
      .replaceAll('Ł', 'L')
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty);
  if (words.isEmpty) return null;
  return words.map((word) => '"${word.replaceAll('"', '""')}"*').join(' ');
}
