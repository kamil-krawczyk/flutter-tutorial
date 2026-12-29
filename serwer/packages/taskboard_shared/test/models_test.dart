// Plik: packages/taskboard_shared/test/models_test.dart
import 'dart:convert';

import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

void main() {
  final task = Task(
    id: 42,
    projectId: 7,
    title: 'Kupić mleko',
    done: false,
    due: DateTime.utc(2026, 12, 24, 18),
    version: 1,
    updatedAt: DateTime.utc(2026, 12, 3, 16, 30),
  );

  test('Task: toJson i fromJson są odwrotne', () {
    final json = jsonDecode(jsonEncode(task.toJson())) as Map<String, Object?>;
    expect(json['due'], '2026-12-24T18:00:00.000Z');
    expect(Task.fromJson(json).toJson(), task.toJson());
  });

  test('Task: brak wymaganego pola to FormatException', () {
    final json = task.toJson()..remove('title');
    expect(() => Task.fromJson(json), throwsFormatException);
  });

  test('Task: zły typ pola to FormatException', () {
    final json = task.toJson()..['done'] = 'nie';
    expect(() => Task.fromJson(json), throwsFormatException);
  });

  test('data bez strefy czasowej jest odrzucana', () {
    expect(() => dateFromJson('2026-12-24T18:00:00'), throwsFormatException);
    expect(
      dateFromJson('2026-12-24T18:00:00Z'),
      DateTime.utc(2026, 12, 24, 18),
    );
  });

  group('TaskPatch', () {
    test('brak pola due = bez zmian', () {
      expect(TaskPatch.fromJson({'done': true}).due, isNull);
    });

    test('due: null = usuń termin', () {
      final patch = TaskPatch.fromJson({'due': null});
      expect(patch.due, isNotNull);
      expect(patch.due!.value, isNull);
    });

    test('toJson zachowuje różnicę', () {
      expect(const TaskPatch(done: true).toJson(), {'done': true});
      expect(const TaskPatch(due: (value: null)).toJson(), {'due': null});
    });

    test('zły typ to FormatException', () {
      expect(() => TaskPatch.fromJson({'done': 'tak'}), throwsFormatException);
    });

    test('wersja: odczyt, zapis i brak wpływu na isEmpty', () {
      final patch = TaskPatch.fromJson({'done': true, 'version': 3});
      expect(patch.version, 3);
      expect(patch.toJson(), {'done': true, 'version': 3});
      expect(const TaskPatch(version: 3).isEmpty, isTrue);
    });
  });

  test('Page: odczyt z JSON-a', () {
    final page = Page.fromJson({
      'items': [task.toJson()],
      'nextCursor': null,
    }, Task.fromJson);
    expect(page.items.single.title, 'Kupić mleko');
    expect(page.nextCursor, isNull);
  });
}
