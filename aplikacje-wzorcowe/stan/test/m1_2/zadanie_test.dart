import 'package:flutter_test/flutter_test.dart';
import 'package:stan/m1_2/zadanie.dart';

void main() {
  test('copyWith, == i toString', () {
    const mleko = Zadanie(id: 1, tytul: 'Kupić mleko');
    final zrobione = mleko.copyWith(zrobione: true);

    expect(mleko.zrobione, isFalse);
    expect(zrobione.zrobione, isTrue);
    expect(zrobione.tytul, 'Kupić mleko');
    expect(zrobione == mleko.copyWith(zrobione: true), isTrue);
    expect(identical(zrobione, mleko.copyWith(zrobione: true)), isFalse);
    expect(zrobione == mleko, isFalse);
    expect(
      zrobione.toString(),
      'Zadanie(id: 1, tytul: Kupić mleko, zrobione: true)',
    );
  });

  test('JSON z nazwami pól serwera', () {
    final zadanie = Zadanie.fromJson({
      'id': 7,
      'title': 'Napisać testy',
      'done': true,
    });
    expect(
      zadanie,
      const Zadanie(id: 7, tytul: 'Napisać testy', zrobione: true),
    );
    expect(
      Zadanie.fromJson({'id': 8, 'title': 'Bez pola done'}).zrobione,
      isFalse,
    );
    expect(zadanie.toJson(), {'id': 7, 'title': 'Napisać testy', 'done': true});
  });
}
