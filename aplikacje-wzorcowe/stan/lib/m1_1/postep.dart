import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'cel.dart';

/// Licznik zadań zrobionych dziś. Stan to jedna liczba całkowita.
class Zrobione extends Notifier<int> {
  @override
  int build() => 0;

  void dodaj() => state++;

  void cofnij() {
    if (state > 0) state--;
  }
}

final zrobioneProvider = NotifierProvider<Zrobione, int>(Zrobione.new);

/// Postęp od 0 do 1, wyliczany z dwóch innych providerów.
final postepProvider = Provider<double>((ref) {
  final zrobione = ref.watch(zrobioneProvider);
  final cel = ref.watch(celProvider);
  debugPrint('postepProvider: liczę dla $zrobione z $cel');
  if (cel == 0) return 1;
  return (zrobione / cel).clamp(0.0, 1.0);
});

/// Czy cel jest osiągnięty. Też wyliczany, ale typu bool.
final celOsiagnietyProvider = Provider<bool>((ref) {
  return ref.watch(zrobioneProvider) >= ref.watch(celProvider);
});
