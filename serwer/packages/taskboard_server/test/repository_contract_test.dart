// Plik: packages/taskboard_server/test/repository_contract_test.dart
import 'package:taskboard_server/src/data/database.dart';
import 'package:taskboard_server/src/data/migrations.dart';
import 'package:taskboard_server/src/data/repository.dart';
import 'package:taskboard_server/src/data/sqlite_repository.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

final clock = DateTime.utc(2026, 12, 3, 12);
DateTime now() => clock;

/// Implementacja repozytorium i identyfikatory dwóch użytkowników.
typedef Fixture = (TaskboardRepository, {int ala, int olek});

/// Ten sam zestaw scenariuszy dla każdej implementacji repozytorium.
void main() {
  final implementations = <String, Fixture Function()>{
    'SQLite': () {
      final db = openDatabase(':memory:');
      migrate(db);
      addTearDown(db.close);
      for (final email in ['ala@example.com', 'olek@example.com']) {
        db.execute(
          "INSERT INTO users (email, password_hash, email_verified, created_at) "
          "VALUES (?, '!', 1, 'x')",
          [email],
        );
      }
      return (SqliteRepository(db, now: now), ala: 1, olek: 2);
    },
  };
  implementations.forEach((name, create) {
    group(name, () => repositoryContract(create));
  });
}

void repositoryContract(Fixture Function() create) {
  late TaskboardRepository repo;
  late int ala, olek;
  late Project project;

  setUp(() async {
    (repo, :ala, :olek) = create();
    project = await repo.createProject(
      const NewProject(name: 'Dom'),
      ownerId: ala,
    );
  });

  test('projekt: utworzenie i odczyt', () async {
    expect(project.name, 'Dom');
    expect(project.createdAt, clock);
    expect(project.role, ProjectRole.owner);
    expect((await repo.getProject(project.id, userId: ala))?.name, 'Dom');
    expect(await repo.getProject(999, userId: ala), isNull);
    expect([for (final p in await repo.listProjects(ala)) p.id], [project.id]);
  });

  test('cudzy projekt jest niewidoczny', () async {
    expect(await repo.getProject(project.id, userId: olek), isNull);
    expect(await repo.listProjects(olek), isEmpty);
    expect(await repo.roleFor(project.id, olek), isNull);
  });

  test('członkowie: dodanie, zmiana roli, usunięcie', () async {
    final added = await repo.setMember(
      project.id,
      'OLEK@example.com',
      ProjectRole.viewer,
    );
    expect(added?.userId, olek);
    expect(await repo.roleFor(project.id, olek), ProjectRole.viewer);
    expect(
      (await repo.getProject(project.id, userId: olek))?.role,
      ProjectRole.viewer,
    );
    await repo.setMember(project.id, 'olek@example.com', ProjectRole.editor);
    expect(await repo.roleFor(project.id, olek), ProjectRole.editor);
    expect(
      [for (final m in await repo.listMembers(project.id)) m.email],
      ['ala@example.com', 'olek@example.com'],
    );
    expect(await repo.removeMember(project.id, olek), isTrue);
    expect(await repo.removeMember(project.id, olek), isFalse);
    expect(
      await repo.setMember(project.id, 'nikt@example.com', ProjectRole.viewer),
      isNull,
    );
  });

  test('projekt nie może zostać bez właściciela', () async {
    await expectLater(
      repo.removeMember(project.id, ala),
      throwsA(isA<LastOwner>()),
    );
    await expectLater(
      repo.setMember(project.id, 'ala@example.com', ProjectRole.editor),
      throwsA(isA<LastOwner>()),
    );
    expect(await repo.roleFor(project.id, ala), ProjectRole.owner);
  });

  test('nowe zadanie: wartości domyślne', () async {
    final task = await repo.createTask(
      project.id,
      NewTask(title: 'Mleko', due: DateTime.utc(2026, 12, 24)),
    );
    expect(task.projectId, project.id);
    expect(task.done, isFalse);
    expect(task.version, 1);
    expect(task.due, DateTime.utc(2026, 12, 24));
    expect(task.updatedAt, clock);
    expect((await repo.getTask(task.id))?.title, 'Mleko');
  });

  test('nazwy i tytuły bez białych znaków na brzegach', () async {
    final p = await repo.createProject(
      const NewProject(name: '  Praca '),
      ownerId: ala,
    );
    final t = await repo.createTask(p.id, const NewTask(title: ' Raport\n'));
    expect(p.name, 'Praca');
    expect(t.title, 'Raport');
  });

  test('lista: filtr, kursor i limit', () async {
    final ids = [
      for (var i = 0; i < 5; i++)
        (await repo.createTask(project.id, NewTask(title: 'Z$i'))).id,
    ];
    await repo.updateTask(ids[1], const TaskPatch(done: true));

    List<int> idsOf(List<Task> tasks) => [for (final t in tasks) t.id];
    expect(
      idsOf(await repo.listTasks(project.id, limit: 2)),
      ids.sublist(0, 2),
    );
    expect(
      idsOf(await repo.listTasks(project.id, afterId: ids[2], limit: 10)),
      ids.sublist(3),
    );
    expect(idsOf(await repo.listTasks(project.id, done: true, limit: 10)), [
      ids[1],
    ]);
    expect(
      (await repo.listTasks(project.id, done: false, limit: 10)).length,
      4,
    );
  });

  test('PATCH zmienia tylko podane pola i zwiększa wersję', () async {
    final task = await repo.createTask(
      project.id,
      NewTask(title: 'Mleko', due: DateTime.utc(2026, 12, 24)),
    );
    final renamed = await repo.updateTask(
      task.id,
      const TaskPatch(title: 'Ser'),
    );
    expect(renamed?.title, 'Ser');
    expect(renamed?.due, DateTime.utc(2026, 12, 24));
    expect(renamed?.version, 2);

    final cleared = await repo.updateTask(
      task.id,
      const TaskPatch(due: (value: null)),
    );
    expect(cleared?.due, isNull);
    expect(cleared?.title, 'Ser');
    expect(cleared?.version, 3);

    expect(await repo.updateTask(999, const TaskPatch(done: true)), isNull);
  });

  test('zmiana z aktualną wersją przechodzi, z nieaktualną nie', () async {
    final task = await repo.createTask(project.id, const NewTask(title: 'a'));
    final first = await repo.updateTask(
      task.id,
      const TaskPatch(title: 'b', version: 1),
    );
    expect(first?.version, 2);

    await expectLater(
      repo.updateTask(task.id, const TaskPatch(title: 'c', version: 1)),
      throwsA(
        isA<VersionConflict>().having((e) => e.current.title, 'title', 'b'),
      ),
    );
    expect((await repo.getTask(task.id))?.title, 'b'); // bez zmian
    expect(
      await repo.updateTask(999, const TaskPatch(title: 'x', version: 1)),
      isNull,
    );
  });

  test('usunięcie zadania', () async {
    final task = await repo.createTask(project.id, const NewTask(title: 'x'));
    expect(await repo.deleteTask(task.id), isTrue);
    expect(await repo.deleteTask(task.id), isFalse);
    expect(await repo.getTask(task.id), isNull);
  });

  test('usunięcie projektu zwraca usunięte zadania', () async {
    final a = await repo.createTask(project.id, const NewTask(title: 'a'));
    final b = await repo.createTask(project.id, const NewTask(title: 'b'));
    expect(await repo.deleteProject(project.id), unorderedEquals([a.id, b.id]));
    expect(await repo.getTask(a.id), isNull);
    expect(await repo.deleteProject(project.id), isNull);
  });
}
