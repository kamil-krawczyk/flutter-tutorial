import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'licznik.g.dart';

/// Ile zadań chcesz dziś zrobić.
@riverpod
int cel(Ref ref) => 5;

/// Licznik zadań zrobionych dziś. Ma przetrwać zamknięcie każdego ekranu.
@Riverpod(keepAlive: true)
class Zrobione extends _$Zrobione {
  @override
  int build() => 0;

  void dodaj() => state++;

  void cofnij() {
    if (state > 0) state--;
  }
}

/// Postęp od 0 do 1, wyliczany z dwóch innych providerów.
@riverpod
double postep(Ref ref) {
  final zrobione = ref.watch(zrobioneProvider);
  final cel = ref.watch(celProvider);
  debugPrint('postepProvider: liczę dla $zrobione z $cel');
  if (cel == 0) return 1;
  return (zrobione / cel).clamp(0.0, 1.0);
}
