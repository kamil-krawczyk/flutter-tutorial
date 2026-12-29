// Plik: packages/taskboard_shared/test/validation_test.dart
import 'package:taskboard_shared/taskboard_shared.dart';
import 'package:test/test.dart';

void main() {
  test('poprawne zadanie nie ma błędów', () {
    expect(validateNewTask(const NewTask(title: 'Kupić mleko')), isEmpty);
  });

  test('pusty albo biały tytuł', () {
    final errors = validateNewTask(const NewTask(title: '  \n '));
    expect(errors.single.field, 'title');
    expect(errors.single.message, 'nie może być puste');
  });

  test('długość liczona w znakach, nie w jednostkach UTF-16', () {
    final emoji = '👍' * maxTaskTitleLength; // 400 jednostek UTF-16
    expect(validateNewTask(NewTask(title: emoji)), isEmpty);
    expect(validateNewTask(NewTask(title: '$emoji!')), hasLength(1));
  });

  test('pusty PATCH i zły tytuł w PATCH', () {
    expect(
      validateTaskPatch(const TaskPatch()).single.message,
      'brak pól do zmiany',
    );
    expect(validateTaskPatch(const TaskPatch(title: '')).single.field, 'title');
    expect(validateTaskPatch(const TaskPatch(done: true)), isEmpty);
  });

  test('Problem: JSON w obie strony', () {
    const problem = Problem(
      type: 'validation',
      title: 'Niepoprawne dane',
      status: 422,
      errors: [FieldError('title', 'nie może być puste')],
      requestId: 'abc',
    );
    final copy = Problem.fromJson(problem.toJson());
    expect(copy.toJson(), problem.toJson());
    expect(problem.toJson().containsKey('detail'), isFalse);
  });
}
