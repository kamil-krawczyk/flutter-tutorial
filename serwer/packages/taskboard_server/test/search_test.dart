// Plik: packages/taskboard_server/test/search_test.dart
import 'package:taskboard_server/src/data/sqlite_repository.dart';
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late SqliteRepository repo;
  late int projectId;

  setUp(() async {
    final db = testDatabase();
    repo = testRepository(db);
    db.execute(
      "INSERT INTO users (email, password_hash, created_at) VALUES ('a@b.c', '!', 'x')",
    );
    projectId = (await repo.createProject(
      const NewProject(name: 'Dom'),
      ownerId: 1,
    )).id;
    for (final title in [
      'Żółty ser',
      'Kupić mleko',
      'Mleko owsiane',
      'Bilety do Łodzi',
      'Raport "Q4" AND podsumowanie',
    ]) {
      await repo.createTask(projectId, NewTask(title: title));
    }
  });

  Future<List<String>> search(String query) async => [
    for (final task in await repo.listTasks(projectId, query: query, limit: 10))
      task.title,
  ];

  test('bez polskich znaków i wielkości liter', () async {
    expect(await search('zolty'), ['Żółty ser']);
    expect(await search('LODZI'), ['Bilety do Łodzi']);
    expect(await search('łodzi'), ['Bilety do Łodzi']);
  });

  test('początek słowa i kilka słów naraz', () async {
    expect(await search('mle'), ['Kupić mleko', 'Mleko owsiane']);
    expect(await search('mleko ows'), ['Mleko owsiane']);
  });

  test('znaki specjalne FTS5 są zwykłym tekstem', () async {
    expect(await search('"Q4"'), ['Raport "Q4" AND podsumowanie']);
    expect(await search('AND'), ['Raport "Q4" AND podsumowanie']);
    // Niedomknięty cudzysłów nie psuje zapytania; tokenizer go pomija.
    expect(await search('mleko"'), ['Kupić mleko', 'Mleko owsiane']);
  });

  test('indeks nadąża za zmianami tytułu i usunięciami', () async {
    final task = (await repo.listTasks(
      projectId,
      query: 'ser',
      limit: 1,
    )).single;
    await repo.updateTask(task.id, const TaskPatch(title: 'Masło'));
    expect(await search('ser'), isEmpty);
    expect(await search('maslo'), ['Masło']);

    await repo.deleteTask(task.id);
    expect(await search('maslo'), isEmpty);
  });

  test('ftsQuery', () {
    expect(ftsQuery(null), isNull);
    expect(ftsQuery('   '), isNull);
    expect(ftsQuery('Łódź  "x"'), '"Lódź"* """x"""*');
  });
}
