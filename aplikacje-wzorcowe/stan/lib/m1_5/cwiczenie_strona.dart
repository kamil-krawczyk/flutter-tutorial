import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../m1_2/zadanie.dart';
import 'zadania.dart';

part 'cwiczenie_strona.g.dart';

/// Fragment listy zadań. Dwa parametry: generator sam porówna oba.
@riverpod
Future<List<Zadanie>> stronaZadan(
  Ref ref, {
  required int od,
  required int ile,
}) async {
  final wszystkie = await ref.watch(repozytoriumProvider).pobierz();
  return wszystkie.skip(od).take(ile).toList();
}
